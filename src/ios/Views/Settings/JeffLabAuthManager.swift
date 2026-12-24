import Foundation
import Security
import SwiftUI
import UniformTypeIdentifiers

let JEFF_SITE_ORIGIN = "https://jefflab.ir"
let JEFF_API_BASE_URL = "https://api.jefflab.ir/v1"
let JEFF_PROVIDER_ID = "jefflab_primary"
let JEFF_DEFAULT_GROUP_ID = "jeff_default_group"

enum JeffNetworkErrorType: Equatable {
    case none
    case noInternet
    case timeout
    case sslError
    case serverError
    case banned
    case unknown
}

struct JeffUserInfo: Codable, Equatable {
    var id: String = ""
    var name: String = ""
    var email: String = ""
    var role: String = ""
}

struct JeffWalletInfo: Codable, Equatable {
    var balanceUsd: Double = 0.0
    var balanceToman: Int64 = 0
    var balanceDisplay: String = "۰ تومان"
    var energyPercent: Int = 0
    var isPaidCustomer: Bool = false
    var apiAccessEnabled: Bool = true
    var allowedConcurrency: Int = 1
    var validityLabel: String = ""
    var expiresAtJalali: String = ""
}

struct JeffRemoteModel: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    var role: String = ""
    var contextLength: Int? = nil
    var maxOutputTokens: Int? = nil
}

struct JeffAuthError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private enum JeffKeychain {
    private static let service = "ir.jefflab.app.auth.v2"

    static func save(_ value: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var add = query
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func load(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let str = String(data: data, encoding: .utf8) else {
            return ""
        }
        return str.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func clearAll() {
        for acc in ["session_token", "api_key"] {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: acc,
            ]
            SecItemDelete(query as CFDictionary)
        }
    }
}

@MainActor
final class JeffLabAuthManager: ObservableObject {
    static let shared = JeffLabAuthManager()

    @Published private(set) var initialized: Bool = false
    @Published private(set) var loading: Bool = false
    @Published private(set) var authenticated: Bool = false
    @Published private(set) var hasSavedSession: Bool = false
    @Published private(set) var isBanned: Bool = false
    @Published private(set) var banReason: String? = nil
    @Published private(set) var user: JeffUserInfo? = nil
    @Published private(set) var wallet: JeffWalletInfo? = nil
    @Published private(set) var subscription: JeffActiveSubscription? = nil
    @Published private(set) var plansCatalog: [JeffSubPlan] = []
    @Published private(set) var models: [JeffRemoteModel] = []
    @Published private(set) var lastSyncedAt: Date? = nil
    @Published private(set) var lastError: String? = nil
    @Published private(set) var startupErrorType: JeffNetworkErrorType = .none
    @Published private(set) var startupErrorMessage: String? = nil
    @Published var pendingPaymentOrderId: String? = UserDefaults.standard.string(forKey: "jeff_pending_payment_order_id")
    @Published var paymentVerifying: Bool = false
    @Published var latestPaymentResult: JeffPaymentStatusResult? = nil

    private let defaultsApiBaseKey = "jeff_auth_api_base_url"
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 30
        cfg.waitsForConnectivity = false
        self.session = URLSession(configuration: cfg)

        // Synchronous session check before first SwiftUI frame -> zero Intro flash
        let saved = JeffKeychain.load(account: "session_token")
        let hasToken = !saved.isEmpty
        self.initialized = true
        self.hasSavedSession = hasToken
        self.loading = hasToken
    }

    var sessionToken: String {
        JeffKeychain.load(account: "session_token")
    }

    private var storedApiKey: String {
        JeffKeychain.load(account: "api_key")
    }

    /// Strict allowlisted credentials for Jeff Lab `/v1/files` uploads.
    /// Never returns credentials for non-HTTPS or non-jefflab.ir endpoints.
    nonisolated static func isJeffURL(_ urlString: String?) -> Bool {
        guard let raw = urlString?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let url = URL(string: raw),
              let host = url.host?.lowercased() else { return false }
        return ["api.jefflab.ir", "jefflab.ir", "www.jefflab.ir"].contains(host)
    }

    nonisolated static func preferredAcceptLanguage() -> String {
        let code = JeffI18n.langCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return code.isEmpty ? "en" : code
    }

    private var lastExpiryHandledAt: Date = .distantPast

    func handleSessionExpired(reason: String? = nil) {
        guard authenticated || hasSavedSession else { return }
        let now = Date()
        guard now.timeIntervalSince(lastExpiryHandledAt) >= 3.0 else { return }
        lastExpiryHandledAt = now
        clearLocalSessionAndProviders()
        let clean = reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let clean, !clean.isEmpty, !clean.lowercased().hasPrefix("http ") {
            lastError = clean
        } else {
            lastError = JeffI18n.t("err_auth")
        }
    }

    nonisolated static func uploadCredentialsIfAllowed() -> (baseUrl: String, apiKey: String)? {
        let key = JeffKeychain.load(account: "api_key").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let rawBase = (UserDefaults.standard.string(forKey: "jeff_auth_api_base_url") ?? JEFF_API_BASE_URL)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = rawBase.hasSuffix("/") ? String(rawBase.dropLast()) : rawBase
        guard let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              ["api.jefflab.ir", "jefflab.ir", "www.jefflab.ir"].contains(host) else {
            return nil
        }
        return (trimmed, key)
    }

    private func saveSessionToken(_ token: String) {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            JeffKeychain.save(clean, account: "session_token")
        }
    }

    private func classifyError(_ error: Error) -> (JeffNetworkErrorType, String) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorTimedOut:
                return (.timeout, "زمان اتصال به سرور Jeff به پایان رسید. لطفاً دوباره تلاش کنید.")
            case NSURLErrorSecureConnectionFailed,
                 NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateUntrusted,
                 NSURLErrorServerCertificateHasUnknownRoot,
                 NSURLErrorServerCertificateNotYetValid,
                 NSURLErrorClientCertificateRejected,
                 NSURLErrorClientCertificateRequired:
                return (.sslError, "خطا در برقراری اتصال امن (SSL). لطفاً تاریخ گوشی یا تنظیمات VPN را بررسی کنید.")
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorCannotFindHost,
                 NSURLErrorCannotConnectToHost,
                 NSURLErrorDNSLookupFailed,
                 NSURLErrorDataNotAllowed,
                 NSURLErrorInternationalRoamingOff:
                return (.noInternet, "اتصال به اینترنت برقرار نیست. لطفاً Wi-Fi، اینترنت همراه یا VPN خود را بررسی کنید.")
            default:
                return (.noInternet, "خطا در اتصال به سرور Jeff. لطفاً وضعیت اینترنت را بررسی کنید.")
            }
        }
        return (.noInternet, "خطا در اتصال به سرور Jeff. لطفاً وضعیت اینترنت را بررسی کنید.")
    }

    private func classifyHttpStatus(_ code: Int, detail: String? = nil) -> (JeffNetworkErrorType, String) {
        let clean = detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if code == 429 {
            return (.serverError, clean.isEmpty ? "تعداد درخواست‌ها بیش از حد مجاز است. لطفاً چند ثانیه صبر کنید." : clean)
        }
        if (500...599).contains(code) {
            return (.serverError, "سرور Jeff موقتاً در دسترس نیست (کد \(code)). لطفاً لحظاتی دیگر تلاش کنید.")
        }
        return (.unknown, clean.isEmpty ? "خطا در همگام‌سازی حساب با سرور (کد \(code))." : clean)
    }

    private func makeJSONRequest(path: String, method: String = "POST", body: [String: Any]? = nil, bearer: String? = nil) throws -> URLRequest {
        guard let url = URL(string: "\(JEFF_SITE_ORIGIN)\(path)") else {
            throw JeffAuthError(message: "Invalid server URL")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("1", forHTTPHeaderField: "X-JeffGram-Client")
        if let bearer, !bearer.isEmpty {
            req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }
        return req
    }

    // ─── 1. Login ─────────────────────────────────────────────────────────────
    func login(email: String, password: String) async -> Result<Void, JeffAuthError> {
        loading = true
        lastError = nil
        do {
            let req = try makeJSONRequest(path: "/api/v1/auth/login", body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "password": password,
                "terms_accepted": true,
            ])
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

            if (obj["is_banned"] as? Bool) == true {
                let msg = (obj["detail"] as? String) ?? "حساب کاربری شما مسدود شده است."
                loading = false
                isBanned = true
                banReason = msg
                startupErrorType = .banned
                startupErrorMessage = msg
                return .failure(JeffAuthError(message: msg))
            }

            let rawToken = (obj["token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let altToken = (obj["jeff_token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let token = (rawToken?.isEmpty == false ? rawToken : altToken) ?? ""
            let ok = (obj["ok"] as? Bool) == true

            guard (200...299).contains(code), ok, !token.isEmpty else {
                let msg = (obj["detail"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalMsg = (msg?.isEmpty == false ? msg! : "ایمیل یا رمز عبور صحیح نیست.")
                loading = false
                lastError = finalMsg
                return .failure(JeffAuthError(message: finalMsg))
            }

            saveSessionToken(token)
            hasSavedSession = true
            let synced = await syncAndProvision()
            if synced {
                return .success(())
            } else {
                return .failure(JeffAuthError(message: lastError ?? "خطا در همگام‌سازی حساب"))
            }
        } catch {
            let (_, msg) = classifyError(error)
            loading = false
            lastError = msg
            return .failure(JeffAuthError(message: msg))
        }
    }

    // ─── 2. Send Signup OTP ───────────────────────────────────────────────────
    func sendSignupOtp(
        name: String,
        email: String,
        password: String,
        birthDateIso: String,
        referralCode: String = ""
    ) async -> Result<String, JeffAuthError> {
        do {
            let req = try makeJSONRequest(path: "/api/v1/auth/send-otp", body: [
                "name": name.trimmingCharacters(in: .whitespacesAndNewlines),
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "password": password,
                "birth_date": birthDateIso.trimmingCharacters(in: .whitespacesAndNewlines),
                "referral_code": referralCode.trimmingCharacters(in: .whitespacesAndNewlines),
                "terms_accepted": true,
            ])
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            if (200...299).contains(code), (obj["ok"] as? Bool) == true {
                let msg = (obj["message"] as? String) ?? "کد تایید به ایمیل شما ارسال شد."
                return .success(msg)
            }
            let detail = (obj["detail"] as? String) ?? "ارسال کد تایید ناموفق بود."
            return .failure(JeffAuthError(message: detail))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    // ─── 3. Verify Signup OTP ─────────────────────────────────────────────────
    func verifySignupOtp(email: String, otpCode: String) async -> Result<Void, JeffAuthError> {
        loading = true
        lastError = nil
        do {
            let cleanOtp = otpCode.filter { $0.isASCII && $0.isNumber }
            let req = try makeJSONRequest(path: "/api/v1/auth/verify-otp", body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "otp_code": cleanOtp,
            ])
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let rawToken = (obj["token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let altToken = (obj["jeff_token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let token = (rawToken?.isEmpty == false ? rawToken : altToken) ?? ""

            guard (200...299).contains(code), (obj["ok"] as? Bool) == true, !token.isEmpty else {
                let detail = (obj["detail"] as? String) ?? "کد تایید نامعتبر یا منقضی شده است."
                loading = false
                lastError = detail
                return .failure(JeffAuthError(message: detail))
            }

            saveSessionToken(token)
            hasSavedSession = true
            let synced = await syncAndProvision()
            if synced {
                return .success(())
            } else {
                return .failure(JeffAuthError(message: lastError ?? "خطا در همگام‌سازی حساب"))
            }
        } catch {
            let (_, msg) = classifyError(error)
            loading = false
            lastError = msg
            return .failure(JeffAuthError(message: msg))
        }
    }

    // ─── 4. Forgot Password Send OTP ──────────────────────────────────────────
    func sendForgotPasswordOtp(email: String) async -> Result<String, JeffAuthError> {
        do {
            let req = try makeJSONRequest(path: "/api/v1/auth/forgot-password", body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            ])
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            if (200...299).contains(code), (obj["ok"] as? Bool) == true {
                let msg = (obj["message"] as? String) ?? "کد بازیابی رمز عبور به ایمیل شما ارسال شد."
                return .success(msg)
            }
            let detail = (obj["detail"] as? String) ?? "ارسال کد بازیابی ناموفق بود."
            return .failure(JeffAuthError(message: detail))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    // ─── 5. Reset Password ────────────────────────────────────────────────────
    func resetPassword(email: String, otpCode: String, newPassword: String) async -> Result<Void, JeffAuthError> {
        loading = true
        lastError = nil
        do {
            let cleanOtp = otpCode.filter { $0.isASCII && $0.isNumber }
            let req = try makeJSONRequest(path: "/api/v1/auth/reset-password", body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "otp_code": cleanOtp,
                "new_password": newPassword,
            ])
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let rawToken = (obj["token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let altToken = (obj["jeff_token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let token = (rawToken?.isEmpty == false ? rawToken : altToken) ?? ""

            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در تغییر رمز عبور."
                loading = false
                lastError = detail
                return .failure(JeffAuthError(message: detail))
            }

            if !token.isEmpty {
                saveSessionToken(token)
                hasSavedSession = true
                let synced = await syncAndProvision()
                if synced {
                    return .success(())
                } else {
                    return .failure(JeffAuthError(message: lastError ?? "خطا در ورود مجدد"))
                }
            }
            loading = false
            return .success(())
        } catch {
            let (_, msg) = classifyError(error)
            loading = false
            lastError = msg
            return .failure(JeffAuthError(message: msg))
        }
    }

    // ─── 6. Bootstrap Sync & Auto-Provisioning ────────────────────────────────
    @discardableResult
    func syncAndProvision(silent: Bool = false) async -> Bool {
        let savedToken = sessionToken
        if savedToken.isEmpty {
            initialized = true
            hasSavedSession = false
            if !silent { loading = false }
            authenticated = false
            startupErrorType = .none
            startupErrorMessage = nil
            return false
        }

        initialized = true
        hasSavedSession = true
        if !silent { loading = true }
        if !silent { lastError = nil }
        startupErrorType = .none
        startupErrorMessage = nil

        do {
            let req = try makeJSONRequest(path: "/api/v1/jeffgram/bootstrap", method: "GET", bearer: savedToken)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

            if code == 401 || code == 403 {
                if (obj?["is_banned"] as? Bool) == true {
                    let banMsg = (obj?["detail"] as? String) ?? "حساب کاربری شما مسدود شده است."
                    clearLocalSessionAndProviders()
                    isBanned = true
                    banReason = banMsg
                    startupErrorType = .banned
                    startupErrorMessage = banMsg
                    lastSyncedAt = Date()
                    return false
                }
                clearLocalSessionAndProviders()
                lastSyncedAt = Date()
                return false
            }

            guard (200...299).contains(code), let json = obj else {
                let detail = obj?["detail"] as? String
                let (errType, errMsg) = classifyHttpStatus(code, detail: detail)
                if !silent { loading = false }
                lastError = errMsg
                startupErrorType = errType
                startupErrorMessage = errMsg
                return false
            }

            return await applyBootstrap(json)
        } catch {
            let (errType, errMsg) = classifyError(error)
            if !silent { loading = false }
            lastError = errMsg
            startupErrorType = errType
            startupErrorMessage = errMsg
            return false
        }
    }

    private func applyBootstrap(_ data: [String: Any]) async -> Bool {
        if (data["is_banned"] as? Bool) == true {
            let banMsg = (data["detail"] as? String) ?? "حساب کاربری شما مسدود شده است."
            clearLocalSessionAndProviders()
            isBanned = true
            banReason = banMsg
            startupErrorType = .banned
            startupErrorMessage = banMsg
            lastSyncedAt = Date()
            return false
        }

        let isAuth = (data["authenticated"] as? Bool) == true
        guard isAuth, let userObj = data["user"] as? [String: Any] else {
            clearLocalSessionAndProviders()
            lastSyncedAt = Date()
            return false
        }

        let newToken = (data["session_token"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let newToken, !newToken.isEmpty {
            saveSessionToken(newToken)
        }

        let rawApiKey = (data["api_key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = (rawApiKey?.isEmpty == false ? rawApiKey! : storedApiKey)
        if !apiKey.isEmpty {
            JeffKeychain.save(apiKey, account: "api_key")
        }

        let rawBase = (data["api_base_url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiBaseUrl = (rawBase?.isEmpty == false ? rawBase! : JEFF_API_BASE_URL)
        UserDefaults.standard.set(apiBaseUrl, forKey: defaultsApiBaseKey)

        let parsedUser = JeffUserInfo(
            id: "\(userObj["id"] ?? "")",
            name: (userObj["name"] as? String) ?? "",
            email: (userObj["email"] as? String) ?? "",
            role: (userObj["role"] as? String) ?? ""
        )

        let parsedWallet: JeffWalletInfo? = nil

        let bootstrapModels = parseBootstrapModels(data["available_models"] as? [[String: Any]])
        let liveModels = apiKey.isEmpty ? [] : await fetchLiveGatewayModels(baseUrl: apiBaseUrl, apiKey: apiKey)
        let merged = mergeModels(bootstrap: bootstrapModels, live: liveModels)

        if !apiKey.isEmpty {
            provisionLockedJeffProvider(apiBaseUrl: apiBaseUrl, apiKey: apiKey, models: merged)
        }

        self.initialized = true
        self.hasSavedSession = true
        self.loading = false
        self.authenticated = true
        self.isBanned = false
        self.banReason = nil
        self.user = parsedUser
        self.wallet = parsedWallet
        if let subObj = data["subscription"] as? [String: Any] {
            self.subscription = parseSubscription(subObj)
        }
        self.models = merged
        self.lastSyncedAt = Date()
        self.lastError = nil
        self.startupErrorType = .none
        self.startupErrorMessage = nil
        return true
    }

    private func parseBootstrapModels(_ arr: [[String: Any]]?) -> [JeffRemoteModel] {
        guard let arr else { return [] }
        return arr.compactMap { m in
            guard let id = (m["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty else {
                return nil
            }
            let name = ((m["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? id
            let role = (m["role"] as? String) ?? ""
            let ctx = (m["context_length"] as? NSNumber)?.intValue ?? (m["context_window"] as? NSNumber)?.intValue
            let maxOut = (m["max_output_tokens"] as? NSNumber)?.intValue
            return JeffRemoteModel(id: id, name: name, role: role, contextLength: ctx, maxOutputTokens: maxOut)
        }
    }

    private func fetchLiveGatewayModels(baseUrl: String, apiKey: String) async -> [JeffRemoteModel] {
        let trimmed = baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl
        guard let url = URL(string: "\(trimmed)/models") else { return [] }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let items = obj["data"] as? [[String: Any]] else {
                return []
            }
            return items.compactMap { item in
                guard let id = (item["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty else {
                    return nil
                }
                return JeffRemoteModel(id: id, name: id)
            }
        } catch {
            return []
        }
    }

    private func mergeModels(bootstrap: [JeffRemoteModel], live: [JeffRemoteModel]) -> [JeffRemoteModel] {
        var byId: [String: JeffRemoteModel] = [:]
        var order: [String] = []
        for m in bootstrap {
            if byId[m.id] == nil { order.append(m.id) }
            byId[m.id] = m
        }
        for m in live {
            if byId[m.id] == nil {
                order.append(m.id)
                byId[m.id] = m
            }
        }
        if order.isEmpty {
            return [
                JeffRemoteModel(id: "jeff-4.0-lite", name: "Jeff 4.0 Lite", contextLength: 1_048_576, maxOutputTokens: 128_000),
                JeffRemoteModel(id: "jeff-4.0-thund", name: "Jeff 4.0 Thund", contextLength: 1_048_576, maxOutputTokens: 128_000),
                JeffRemoteModel(id: "jeff-4.0-max", name: "Jeff 4.0 Max", contextLength: 1_048_576, maxOutputTokens: 128_000),
                JeffRemoteModel(id: "jeff-4.0-ultra", name: "Jeff 4.0 Ultra", contextLength: 1_048_576, maxOutputTokens: 128_000),
            ]
        }
        return order.compactMap { byId[$0] }.sorted { JeffModelMeta.rank(for: $0.id) < JeffModelMeta.rank(for: $1.id) }
    }

    private func provisionLockedJeffProvider(apiBaseUrl: String, apiKey: String, models: [JeffRemoteModel]) {
        let store = ProviderConfigStore.shared

        // Remove any non-Jeff providers so only Jeff Lab is active
        for inst in store.instances where inst.id != JEFF_PROVIDER_ID {
            store.removeInstance(inst.id)
        }

        let trimmedBase = apiBaseUrl.hasSuffix("/") ? String(apiBaseUrl.dropLast()) : apiBaseUrl
        let normalizedBase = trimmedBase.hasSuffix("/v1") ? trimmedBase : "\(trimmedBase)/v1"
        let existing = store.instances.first(where: { $0.id == JEFF_PROVIDER_ID })
        if existing == nil || existing?.providerType != .openAI || existing?.customBaseURL != normalizedBase || existing?.appendV1Suffix != false {
            if existing != nil {
                store.removeInstance(JEFF_PROVIDER_ID)
            }
            let jeffInstance = ProviderInstance(
                id: JEFF_PROVIDER_ID,
                label: "Jeff",
                providerType: .openAI,
                credentialType: .apiKey,
                isEnabled: true,
                customBaseURL: normalizedBase,
                appendV1Suffix: false
            )
            store.addInstance(jeffInstance)
        }

        ProviderKeychainHelper.saveAPIKey(apiKey, instanceId: JEFF_PROVIDER_ID)

        let llmModels: [LLMModel] = models.map { m in
            var model = LLMModel(
                id: m.id,
                displayName: m.name,
                provider: "OpenAI",
                modalityOverride: .vision,
                contextWindow: m.contextLength,
                maxOutputTokens: m.maxOutputTokens,
                supportsReasoning: false
            )
            if m.contextLength != nil || m.maxOutputTokens != nil {
                model.limitsReportedByEndpoint = true
            }
            return model
        }
        _ = store.replaceEntries(for: JEFF_PROVIDER_ID, models: llmModels)

        let entryIds = store.config.modelEntries
            .filter { $0.providerInstanceId == JEFF_PROVIDER_ID }
            .map(\.id)

        if !entryIds.isEmpty {
            let targetGroup = ModelGroup(
                id: JEFF_DEFAULT_GROUP_ID,
                name: "Jeff",
                memberEntryIds: entryIds,
                strategy: .fallback,
                fallbackStrategy: .limited
            )
            if store.config.modelGroups.contains(where: { $0.id == JEFF_DEFAULT_GROUP_ID }) {
                store.updateGroup(targetGroup, orderReason: "jeff-sync")
            } else {
                store.addGroup(targetGroup)
            }
            store.defaultPrimaryGroupId = JEFF_DEFAULT_GROUP_ID
        }
    }

    private func clearLocalSessionAndProviders() {
        JeffKeychain.clearAll()
        ProviderKeychainHelper.deleteAPIKey(instanceId: JEFF_PROVIDER_ID)
        let store = ProviderConfigStore.shared
        for inst in store.instances {
            store.removeInstance(inst.id)
        }
        for grp in store.config.modelGroups {
            store.removeGroup(grp.id)
        }
        initialized = true
        hasSavedSession = false
        loading = false
        authenticated = false
        isBanned = false
        banReason = nil
        user = nil
        wallet = nil
        subscription = nil
        plansCatalog = []
        models = []
        startupErrorType = .none
        startupErrorMessage = nil
    }

    // ─── 6b. In-App Charge Account (Server-Driven Quote + Safe Gateway + Deep Link) ───
    private let pendingOrderDefaultsKey = "jeff_pending_payment_order_id"

    func setPendingPaymentOrderId(_ orderId: String?) {
        let clean = orderId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if clean.isEmpty {
            UserDefaults.standard.removeObject(forKey: pendingOrderDefaultsKey)
            pendingPaymentOrderId = nil
        } else {
            UserDefaults.standard.set(clean, forKey: pendingOrderDefaultsKey)
            pendingPaymentOrderId = clean
        }
    }

    func clearPaymentBanner() {
        latestPaymentResult = nil
    }

    func isSafeJeffPaymentURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "jefflab.ir",
              url.path.hasPrefix("/jeff-pay/") else {
            return nil
        }
        return url
    }

    func checkPaymentStatus(orderId: String) async -> Result<JeffPaymentStatusResult, JeffAuthError> {
        let tok = sessionToken
        let cleanId = String(orderId.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }.prefix(64))
        guard !tok.isEmpty, !cleanId.isEmpty else {
            return .failure(JeffAuthError(message: "شناسه سفارش نامعتبر است."))
        }
        do {
            let req = try makeJSONRequest(path: "/api/v1/payment/status/\(cleanId)", method: "GET", bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در بررسی وضعیت سفارش."
                return .failure(JeffAuthError(message: detail))
            }
            let rawRef = (obj["ref_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .success(JeffPaymentStatusResult(
                orderId: (obj["order_id"] as? String) ?? cleanId,
                status: ((obj["status"] as? String) ?? "pending").lowercased(),
                statusLabel: (obj["status_label"] as? String) ?? "",
                statusDescription: (obj["status_description"] as? String) ?? "",
                creditedToman: (obj["credited_toman"] as? NSNumber)?.int64Value ?? (obj["subtotal_toman"] as? NSNumber)?.int64Value ?? 0,
                amountToman: (obj["amount_toman"] as? NSNumber)?.int64Value ?? 0,
                refId: (rawRef?.isEmpty == false ? rawRef : nil)
            ))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    func reverifyPayment(orderId: String) async -> Result<JeffPaymentStatusResult, JeffAuthError> {
        let tok = sessionToken
        let cleanId = String(orderId.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }.prefix(64))
        guard !tok.isEmpty, !cleanId.isEmpty else {
            return .failure(JeffAuthError(message: "شناسه سفارش نامعتبر است."))
        }
        do {
            let req = try makeJSONRequest(path: "/api/v1/payment/reverify/\(cleanId)", method: "POST", body: [:], bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let inv = obj["invoice"] as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در بررسی مجدد صورت‌حساب."
                return .failure(JeffAuthError(message: detail))
            }
            let rawRef = (inv["ref_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let res = JeffPaymentStatusResult(
                orderId: (inv["order_id"] as? String) ?? cleanId,
                status: ((inv["status"] as? String) ?? "pending").lowercased(),
                statusLabel: (inv["status_label"] as? String) ?? "",
                statusDescription: (inv["status_description"] as? String) ?? "",
                creditedToman: (inv["credited_toman"] as? NSNumber)?.int64Value ?? (inv["subtotal_toman"] as? NSNumber)?.int64Value ?? 0,
                amountToman: (inv["amount_toman"] as? NSNumber)?.int64Value ?? 0,
                refId: (rawRef?.isEmpty == false ? rawRef : nil)
            )
            await syncAndProvision()
            return .success(res)
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    func fetchPaymentHistory() async -> Result<[JeffPaymentInvoiceItem], JeffAuthError> {
        let tok = sessionToken
        guard !tok.isEmpty else { return .success([]) }
        do {
            let req = try makeJSONRequest(path: "/api/v1/payment/history", method: "GET", bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در دریافت سوابق پرداخت."
                return .failure(JeffAuthError(message: detail))
            }
            let arr = obj["invoices"] as? [[String: Any]] ?? []
            let items: [JeffPaymentInvoiceItem] = arr.map { it in
                let rawRef = (it["ref_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                return JeffPaymentInvoiceItem(
                    orderId: (it["order_id"] as? String) ?? "",
                    status: ((it["status"] as? String) ?? "pending").lowercased(),
                    statusLabel: (it["status_label"] as? String) ?? "",
                    subtotalToman: (it["subtotal_toman"] as? NSNumber)?.int64Value ?? 0,
                    amountToman: (it["amount_toman"] as? NSNumber)?.int64Value ?? 0,
                    refId: (rawRef?.isEmpty == false ? rawRef : nil),
                    createdAtJalali: (it["created_at_jalali"] as? String) ?? "",
                    canReverify: (it["can_reverify"] as? Bool) ?? false
                )
            }
            return .success(items)
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    @discardableResult
    func handlePaymentCallbackURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        guard (scheme == "ir.jefflab.app" || scheme == "jefflab"), host == "payment" else {
            return false
        }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let rawOid = comps?.queryItems?.first(where: { $0.name == "order_id" })?.value ?? ""
        let cleanOid = String(rawOid.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }.prefix(64))
        let target = cleanOid.isEmpty ? pendingPaymentOrderId : cleanOid
        Task { @MainActor in
            await self.verifyPendingPaymentAndSync(orderId: target)
        }
        return true
    }

    func verifyPendingPaymentAndSync(orderId: String? = nil) async {
        let target = (orderId?.isEmpty == false ? orderId : pendingPaymentOrderId)
        guard let target, !target.isEmpty else { return }
        paymentVerifying = true
        let res = await checkPaymentStatus(orderId: target)
        paymentVerifying = false
        switch res {
        case .success(let st):
            if st.status == "verified" || st.status == "cancelled" || st.status == "failed" {
                setPendingPaymentOrderId(nil)
            }
            latestPaymentResult = st
            await syncAndProvision()
        case .failure:
            await syncAndProvision()
        }
    }

    static func isInsufficientCreditError(_ raw: String) -> Bool {
        let info = JeffErrorPresenter.present(raw)
        if info.kind == .insufficientQuota || info.kind == .planLimit { return true }
        let lower = raw.lowercased()
        return lower.contains("insufficient_quota") || lower.contains("upgrade_required")
            || lower.contains("plan_restricted") || lower.contains("payment required")
            || lower.contains("topup") || lower.contains("top up")
    }

    func fetchUsageChart(range: String = "30d", lang: String = "en") async -> Result<JeffUsageChartData, JeffAuthError> {
        let tok = sessionToken
        guard !tok.isEmpty else {
            return .failure(JeffAuthError(message: "ابتدا وارد حساب کاربری شوید."))
        }
        let allowed = Set(["1d", "7d", "30d", "90d", "1y", "3y"])
        let rk = allowed.contains(range.lowercased()) ? range.lowercased() : "30d"
        let normLang = lang.lowercased().hasPrefix("fa") ? "fa" : "en"
        do {
            let req = try makeJSONRequest(path: "/api/v1/usage/chart?range=\(rk)&lang=\(normLang)", method: "GET", bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در دریافت نمودار مصرف."
                return .failure(JeffAuthError(message: detail))
            }
            let totals = obj["totals"] as? [String: Any] ?? [:]
            let rawBuckets = obj["buckets"] as? [[String: Any]] ?? []
            let buckets: [JeffUsageBucket] = rawBuckets.enumerated().map { idx, b in
                JeffUsageBucket(
                    index: idx,
                    label: (b["label"] as? String) ?? "",
                    usedToman: (b["used_toman"] as? NSNumber)?.int64Value ?? 0,
                    usedUsd: (b["used_usd"] as? NSNumber)?.doubleValue ?? 0.0,
                    requests: (b["requests"] as? NSNumber)?.intValue ?? 0,
                    tokens: (b["tokens"] as? NSNumber)?.int64Value ?? 0
                )
            }
            let rawModels = obj["by_model"] as? [[String: Any]] ?? []
            let models: [JeffUsageModelItem] = rawModels.map { m in
                let mk = (m["model_key"] as? String) ?? "other"
                return JeffUsageModelItem(
                    modelKey: mk,
                    displayName: (m["display_name"] as? String) ?? mk,
                    usedToman: (m["used_toman"] as? NSNumber)?.int64Value ?? 0,
                    usedUsd: (m["used_usd"] as? NSNumber)?.doubleValue ?? 0.0,
                    requests: (m["requests"] as? NSNumber)?.intValue ?? 0,
                    tokens: (m["tokens"] as? NSNumber)?.int64Value ?? 0
                )
            }
            let bd = obj["breakdown"] as? [String: Any] ?? [:]
            let bdApp = bd["app"] as? [String: Any] ?? [:]
            let bdDev = bd["developer_keys"] as? [String: Any] ?? [:]
            return .success(JeffUsageChartData(
                range: (obj["range"] as? String) ?? rk,
                totalToman: (totals["used_toman"] as? NSNumber)?.int64Value ?? 0,
                totalUsd: (totals["used_usd"] as? NSNumber)?.doubleValue ?? 0.0,
                totalRequests: (totals["requests"] as? NSNumber)?.intValue ?? 0,
                totalTokens: (totals["tokens"] as? NSNumber)?.int64Value ?? 0,
                buckets: buckets,
                byModel: models,
                appToman: (bdApp["used_toman"] as? NSNumber)?.int64Value ?? 0,
                appRequests: (bdApp["requests"] as? NSNumber)?.intValue ?? 0,
                devToman: (bdDev["used_toman"] as? NSNumber)?.int64Value ?? 0,
                devRequests: (bdDev["requests"] as? NSNumber)?.intValue ?? 0,
                activeDevKeys: (bdDev["active_keys_count"] as? NSNumber)?.intValue ?? 0
            ))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }


    // ─── 6c. Jeff 4.0 Subscriptions (Catalog, Live Usage, Checkout, Billing Mode) ───
    private func parseSubscription(_ obj: [String: Any]?) -> JeffActiveSubscription? {
        guard let obj else { return nil }
        let enrolled = (obj["enrolled"] as? Bool) ?? false
        guard enrolled else { return nil }
        let pw = obj["primary_window"] as? [String: Any] ?? [:]
        let ww = obj["weekly_window"] as? [String: Any] ?? [:]
        let mw = obj["monthly_window"] as? [String: Any] ?? [:]
        let im = obj["images"] as? [String: Any] ?? [:]
        let vd = obj["videos"] as? [String: Any] ?? [:]
        let packs = obj["allowed_packs"] as? [String] ?? []
        return JeffActiveSubscription(
            enrolled: true,
            planKey: (obj["plan_key"] as? String) ?? "free",
            titleFa: (obj["title_fa"] as? String) ?? "",
            titleEn: (obj["title_en"] as? String) ?? "",
            isFree: (obj["is_free"] as? Bool) ?? false,
            state: ((obj["state"] as? String) ?? "normal").lowercased(),
            billingMode: ((obj["billing_mode"] as? String) ?? "subscription").lowercased(),
            expiresAtJalali: (obj["expires_at_jalali"] as? String) ?? "",
            allowedPacks: packs,
            primaryHours: (pw["hours"] as? NSNumber)?.intValue ?? 5,
            primaryUsedPct: (pw["used_pct"] as? NSNumber)?.doubleValue ?? 0.0,
            primaryResetInFa: (pw["reset_in_fa"] as? String) ?? "",
            primaryResetHHMM: (pw["reset_hhmm"] as? String) ?? "",
            weeklyUsedPct: (ww["used_pct"] as? NSNumber)?.doubleValue ?? 0.0,
            weeklyResetInFa: (ww["reset_in_fa"] as? String) ?? "",
            monthlyUsedPct: (mw["used_pct"] as? NSNumber)?.doubleValue ?? 0.0,
            imageUsedPct: (im["used_pct"] as? NSNumber)?.doubleValue ?? 0.0,
            imageStatus: ((im["status"] as? String) ?? "available").lowercased(),
            imageAccessLabel: (im["access_label"] as? String) ?? "",
            videoAllowed: (vd["allowed"] as? Bool) ?? false,
            videoUsedPct: (vd["used_pct"] as? NSNumber)?.doubleValue ?? 0.0,
            videoStatus: ((vd["status"] as? String) ?? "unavailable").lowercased(),
            videoAccessLabel: (vd["access_label"] as? String) ?? ""
        )
    }

    func fetchPlansCatalog(lang: String = "en") async -> Result<[JeffSubPlan], JeffAuthError> {
        let normLang = lang.lowercased().hasPrefix("fa") ? "fa" : "en"
        guard let url = URL(string: "\(JEFF_SITE_ORIGIN)/api/v1/plans/catalog?lang=\(normLang)&_t=\(Int(Date().timeIntervalSince1970 * 1000))") else {
            return .failure(JeffAuthError(message: "Invalid catalog URL"))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        let tok = sessionToken
        if !tok.isEmpty { req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization") }
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                return .failure(JeffAuthError(message: (obj["detail"] as? String) ?? "Unable to load plans."))
            }
            if let curSub = parseSubscription(obj["current_subscription"] as? [String: Any]) {
                self.subscription = curSub
            }
            let arr = obj["plans"] as? [[String: Any]] ?? []
            let parsed: [JeffSubPlan] = arr.map { p in
                JeffSubPlan(
                    planKey: (p["plan_key"] as? String) ?? "",
                    titleFa: (p["title_fa"] as? String) ?? "",
                    titleEn: (p["title_en"] as? String) ?? "",
                    subtitleFa: (p["subtitle_fa"] as? String) ?? "",
                    isPopular: (p["is_popular"] as? Bool) ?? false,
                    isFreePlan: (p["is_free_plan"] as? Bool) ?? false,
                    isCurrent: (p["is_current"] as? Bool) ?? false,
                    priceToman: (p["price_toman"] as? NSNumber)?.int64Value ?? 0,
                    upgradeDiscountToman: (p["upgrade_discount_toman"] as? NSNumber)?.int64Value ?? 0,
                    subtotalToman: (p["subtotal_toman"] as? NSNumber)?.int64Value ?? 0,
                    windowHours: (p["window_hours"] as? NSNumber)?.intValue ?? 5,
                    allowedPacks: (p["allowed_packs"] as? [String]) ?? [],
                    allowVideo: (p["allow_video"] as? Bool) ?? false,
                    allowPdfInput: (p["allow_pdf_input"] as? Bool) ?? false,
                    allowAudioVideoInput: (p["allow_audio_video_input"] as? Bool) ?? false,
                    quotaTierLabel: (p["quota_tier_label"] as? String) ?? "",
                    imageAccess: (p["image_access"] as? String) ?? "",
                    videoAccess: (p["video_access"] as? String) ?? "",
                    speedLabel: (p["speed_label"] as? String) ?? "",
                    priorityLabel: (p["priority_label"] as? String) ?? "",
                    featuresFa: (p["features_fa"] as? [String]) ?? []
                )
            }
            self.plansCatalog = parsed
            return .success(parsed)
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    var isFreePlan: Bool {
        guard let sub = subscription, sub.enrolled else { return false }
        return sub.isFree || sub.planKey.lowercased() == "free"
    }

    func isPackAllowed(_ rawModelId: String) -> Bool {
        let pack = JeffModelMeta.canonicalId(for: rawModelId).lowercased()
        if let sub = subscription, sub.enrolled {
            let allowed = sub.allowedPacks.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            return allowed.contains(pack)
        }
        if authenticated {
            return true
        }
        return pack == "jeff-4.0-lite"
    }

    func requiredPlanName(for rawModelId: String, isFa: Bool) -> String? {
        let pack = JeffModelMeta.canonicalId(for: rawModelId).lowercased()
        for plan in plansCatalog {
            let hasPack = plan.allowedPacks.contains {
                $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == pack
            }
            if hasPack {
                let name = isFa ? plan.titleFa : plan.titleEn
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? plan.planKey.capitalized : trimmed
            }
        }
        return nil
    }

    func highestAllowedPack() -> String {
        guard let sub = subscription, sub.enrolled else { return "jeff-4.0-lite" }
        let order = ["jeff-4.0-ultra", "jeff-4.0-max", "jeff-4.0-thund", "jeff-4.0-lite"]
        let allowed = Set(sub.allowedPacks.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        return order.first { allowed.contains($0) } ?? "jeff-4.0-lite"
    }

    func fetchSubscriptionStatus() async -> Result<JeffActiveSubscription?, JeffAuthError> {
        let tok = sessionToken
        guard !tok.isEmpty else { return .success(nil) }
        do {
            let req = try makeJSONRequest(path: "/api/v1/subscription/status", method: "GET", bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                return .failure(JeffAuthError(message: (obj["detail"] as? String) ?? "Unable to load subscription."))
            }
            let sub = parseSubscription(obj["subscription"] as? [String: Any])
            self.subscription = sub
            return .success(sub)
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    func createSubscriptionOrder(planKey: String) async -> Result<JeffPaymentOrderResult, JeffAuthError> {
        let tok = sessionToken
        guard !tok.isEmpty else {
            return .failure(JeffAuthError(message: "ابتدا وارد حساب کاربری شوید."))
        }
        let body: [String: Any] = [
            "plan_key": planKey.lowercased(),
            "source": "app",
            "return_origin": "ir.jefflab.app://payment/callback",
        ]
        do {
            let req = try makeJSONRequest(path: "/api/v1/subscription/create", method: "POST", body: body, bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let payUrlStr = (obj["payment_url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let orderId = (obj["order_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard (200...299).contains(code),
                  (obj["ok"] as? Bool) == true,
                  !orderId.isEmpty,
                  let safeUrl = isSafeJeffPaymentURL(payUrlStr) else {
                return .failure(JeffAuthError(message: (obj["detail"] as? String) ?? "خطا در ایجاد سفارش اشتراک."))
            }
            setPendingPaymentOrderId(orderId)
            return .success(JeffPaymentOrderResult(
                orderId: orderId,
                paymentUrl: safeUrl,
                subtotalToman: (obj["subtotal_toman"] as? NSNumber)?.int64Value ?? 0,
                taxToman: (obj["tax_toman"] as? NSNumber)?.int64Value ?? 0,
                amountToman: (obj["amount_toman"] as? NSNumber)?.int64Value ?? 0,
                expiresAt: (obj["expires_at"] as? NSNumber)?.int64Value ?? 0
            ))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    // ─── 7. Logout ────────────────────────────────────────────────────────────
    func logout() async {
        let token = sessionToken
        if !token.isEmpty {
            if let req = try? makeJSONRequest(path: "/api/v1/auth/logout", method: "POST", body: [:], bearer: token) {
                _ = try? await session.data(for: req)
            }
        }
        clearLocalSessionAndProviders()
    }
}

struct JeffPaymentOrderResult {
    let orderId: String
    let paymentUrl: URL
    let subtotalToman: Int64
    let taxToman: Int64
    let amountToman: Int64
    let expiresAt: Int64
}

struct JeffPaymentStatusResult: Equatable {
    let orderId: String
    let status: String
    let statusLabel: String
    let statusDescription: String
    let creditedToman: Int64
    let amountToman: Int64
    let refId: String?
}

struct JeffPaymentInvoiceItem: Identifiable, Equatable {
    var id: String { orderId }
    let orderId: String
    let status: String
    let statusLabel: String
    let subtotalToman: Int64
    let amountToman: Int64
    let refId: String?
    let createdAtJalali: String
    let canReverify: Bool
}

struct JeffUsageBucket: Identifiable, Equatable {
    var id: Int { index }
    let index: Int
    let label: String
    let usedToman: Int64
    let usedUsd: Double
    let requests: Int
    let tokens: Int64
}

struct JeffUsageModelItem: Identifiable, Equatable {
    var id: String { modelKey }
    let modelKey: String
    let displayName: String
    let usedToman: Int64
    let usedUsd: Double
    let requests: Int
    let tokens: Int64
}

struct JeffUsageChartData: Equatable {
    let range: String
    let totalToman: Int64
    let totalUsd: Double
    let totalRequests: Int
    let totalTokens: Int64
    let buckets: [JeffUsageBucket]
    let byModel: [JeffUsageModelItem]
    let appToman: Int64
    let appRequests: Int
    let devToman: Int64
    let devRequests: Int
    let activeDevKeys: Int
}

struct JeffSubPlan: Identifiable, Equatable {
    var id: String { planKey }
    let planKey: String
    let titleFa: String
    let titleEn: String
    let subtitleFa: String
    let isPopular: Bool
    let isFreePlan: Bool
    let isCurrent: Bool
    let priceToman: Int64
    let upgradeDiscountToman: Int64
    let subtotalToman: Int64
    let windowHours: Int
    let allowedPacks: [String]
    let allowVideo: Bool
    let allowPdfInput: Bool
    let allowAudioVideoInput: Bool
    let quotaTierLabel: String
    let imageAccess: String
    let videoAccess: String
    let speedLabel: String
    let priorityLabel: String
    let featuresFa: [String]
}

struct JeffActiveSubscription: Equatable {
    var enrolled: Bool
    var planKey: String
    var titleFa: String
    var titleEn: String
    var isFree: Bool
    var state: String
    var billingMode: String
    var expiresAtJalali: String
    var allowedPacks: [String]
    var primaryHours: Int
    var primaryUsedPct: Double
    var primaryResetInFa: String
    var primaryResetHHMM: String
    var weeklyUsedPct: Double
    var weeklyResetInFa: String
    var monthlyUsedPct: Double
    var imageUsedPct: Double
    var imageStatus: String
    var imageAccessLabel: String
    var videoAllowed: Bool
    var videoUsedPct: Double
    var videoStatus: String
    var videoAccessLabel: String
}

// MARK: - Jeff 4.0 Mode Manager (Thread-Safe & Zero Concurrency Warnings)
public enum JeffModeStore {
    public static let defaultsKey = "jeff_chat_mode_v4"
    public static var currentWireValue: String {
        UserDefaults.standard.string(forKey: defaultsKey) ?? "chat"
    }
    public static var currentIsDoMode: Bool {
        currentWireValue == "do"
    }
}

enum JeffChatMode: String, CaseIterable {
    case doMode = "do"
    case chat = "chat"
}

@MainActor
final class JeffModeManager: ObservableObject {
    static let shared = JeffModeManager()

    @Published var mode: JeffChatMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: JeffModeStore.defaultsKey)
        }
    }

    private static let v5MigratedKey = "jeff_mode_default_chat_v5"
    private init() {
        if !UserDefaults.standard.bool(forKey: Self.v5MigratedKey) {
            UserDefaults.standard.set(true, forKey: Self.v5MigratedKey)
            UserDefaults.standard.set("chat", forKey: JeffModeStore.defaultsKey)
            self.mode = .chat
            return
        }
        let raw = UserDefaults.standard.string(forKey: JeffModeStore.defaultsKey) ?? "chat"
        self.mode = raw == "do" ? .doMode : .chat
    }

    var isDoMode: Bool { mode == .doMode }
    var wireValue: String { mode.rawValue }

    func toggle() {
        mode = isDoMode ? .chat : .doMode
    }

    nonisolated static func cleanChatSystemPrompt(isFa: Bool) -> String {
        if isFa {
            return "شما دستیار هوش مصنوعی Jeff هستید و اکنون در حالت گفتگو (Chat Mode) قرار دارید. "
                + "در این حالت فقط ابزارهای ترمینال لینوکس، فایل‌های سیستم و مرورگر عامل غیرفعال هستند، اما قابلیت‌های داخلی مثل تحلیل فایل‌های پیوست‌شده (ویدیو، صوت، تصویر و سند)، ساخت/ویرایش تصویر، تولید پیام صوتی (ویس) و جستجوی وب کاملاً فعال‌اند. "
                + "اگر کاربر لینک ویدیو یا یوتیوب خواست، لینک مستقیم را در پاسخ بیاور تا در برنامه پخش شود. پاسخ‌ها را طبیعی، روان و به زبان کاربر بنویس."
        }
        return "You are Jeff AI assistant in direct Chat Mode. "
            + "Local Linux shell, workspace file, and agent browser tools are disabled in this mode, while built-in analysis of attached media (video, audio, images, documents), image creation/editing, voice/TTS audio generation, and web search remain active. "
            + "Never mention shell commands, ffmpeg, apk add, or local /var/jeff paths. Reply naturally, accurately, and concisely in the user's language."
    }

    static func suggestedPrompts(for modelId: String, isDo: Bool, isFa: Bool) -> [(title: String, prompt: String, icon: String)] {
        let mk = modelId.lowercased()
        if mk.contains("ultra") {
            if isDo {
                return isFa ? [
                    ("ساخت پروژه کامل", "یک اپلیکیشن وب مدرن چندصفحه‌ای با HTML/CSS/JS بساز و تستش کن.", "sparkles"),
                    ("تحلیل فایل و رسانه", "فایل یا ویدیویی که می‌فرستم را دقیق تحلیل و خلاصه اجرایی تهیه کن.", "film"),
                    ("ممیزی عمیق کد", "ساختار پوشه فعلی را بررسی کن و باگ‌های امنیتی و کارایی را گزارش بده.", "shield.checkerboard"),
                    ("تحقیق چندمرحله‌ای", "مقایسه فنی جامع برای انتخاب معماری سرور مقیاس‌پذیر آماده کن.", "chart.bar.doc.horizontal"),
                ] : [
                    ("Build a complete web app", "Build a polished multi-section web app in workspace and verify it runs cleanly.", "sparkles"),
                    ("Analyze media & docs", "Inspect the file, audio, or video I share and write an executive summary.", "film"),
                    ("Deep security audit", "Audit the workspace files for security, memory, and performance bottlenecks.", "shield.checkerboard"),
                    ("Multi-step research", "Compare scalable cloud architectures and produce a structured decision table.", "chart.bar.doc.horizontal"),
                ]
            }
            return isFa ? [
                ("حل مسئله پیچیده", "یک الگوریتم بهینه برای زمان‌بندی تسک‌ها با توضیح ریاضی طراحی کن.", "brain"),
                ("معماری سیستم", "معماری میکروسرویس برای ۱۰۰ هزار کاربر هم‌زمان را کامل طراحی کن.", "cpu"),
                ("نگارش تخصصی", "یک طرح فنی و تجاری جامع برای معرفی محصول AI بنویس.", "doc.text"),
                ("تصویر حرفه‌ای", "یک تصویر سینمایی با نورپردازی حرفه‌ای برای صفحه اول محصولم بساز.", "photo"),
            ] : [
                ("Deep reasoning", "Design an optimal scheduling algorithm with clear complexity trade-offs.", "brain"),
                ("System architecture", "Architect a fault-tolerant backend capable of handling 100k concurrent users.", "cpu"),
                ("Executive writing", "Draft a crisp technical specification and launch brief for an AI product.", "doc.text"),
                ("Studio image", "Create a minimalist, studio-lit hero image for a modern tech website.", "photo"),
            ]
        }
        if mk.contains("max") {
            if isDo {
                return isFa ? [
                    ("کدنویسی و تست", "یک اسکریپت پایتون کامل برای پردازش داده بنویس و در ترمینال اجرا کن.", "sparkles"),
                    ("بررسی PDF حجیم", "سند PDF داخل پوشه را بخوان و نکات کلیدی را فهرست کن.", "doc.richtext"),
                    ("رفع خطای پروژه", "لاگ خطاهای فعلی را پیدا کن، دلیل ریشه‌ای را بگو و اصلاحش کن.", "wrench.and.screwdriver"),
                    ("تولید داکیومنت", "برای فایل‌های موجود مستندات Markdown تمیز و خوانا تولید کن.", "book"),
                ] : [
                    ("Code & run tests", "Write a Python data pipeline script in the workspace and run it.", "sparkles"),
                    ("Analyze long PDF", "Read the PDF in attachments and extract every key finding and number.", "doc.richtext"),
                    ("Debug workspace", "Find the root cause of errors in the project files and fix them.", "wrench.and.screwdriver"),
                    ("Generate docs", "Create clean Markdown documentation summarizing the current workspace.", "book"),
                ]
            }
            return isFa ? [
                ("مهندسی نرم‌افزار", "این کلاس را از نظر خوانایی، خطاهای لبه‌ای و سرعت بهینه بازنویسی کن.", "chevron.left.forwardslash.chevron.right"),
                ("تحلیل دقیق", "مزایا و معایب این تصمیم فنی را به‌صورت جدولی و بی‌طرف بررسی کن.", "list.bullet.rectangle"),
                ("تولید تصویر باکیفیت", "یک پوستر مینیمال و مدرن با تم تیره برای معرفی محصول بساز.", "photo.artframe"),
                ("ترجمه تخصصی", "این متن فنی انگلیسی را روان و دقیق به فارسی مهندسی برگردان.", "globe"),
            ] : [
                ("Refactor code", "Review and refactor my snippet for edge cases, clarity, and speed.", "chevron.left.forwardslash.chevron.right"),
                ("Deep comparison", "Compare the trade-offs of two approaches in a structured table.", "list.bullet.rectangle"),
                ("Create poster", "Generate a sleek dark-mode editorial poster for a software launch.", "photo.artframe"),
                ("Technical summary", "Distill a dense technical article into crisp actionable takeaways.", "globe"),
            ]
        }
        if mk.contains("thund") {
            if isDo {
                return isFa ? [
                    ("اجرای دستور لینوکس", "وضعیت فایل‌ها و فضای پوشه workspace را بررسی و گزارش بده.", "sparkles"),
                    ("جستجو و خلاصه وب", "آخرین روش‌های بهینه‌سازی سرعت وب را پیدا و جمع‌بندی کن.", "magnifyingglass"),
                    ("تبدیل و مرتب‌سازی", "فایل‌های CSV داخل پوشه را تمیز و نمودار خلاصه بساز.", "tablecells"),
                    ("ویرایش سریع فایل", "یک صفحه HTML واکنش‌گرا و تمیز بساز و پیش‌نمایش بده.", "doc.badge.gearshape"),
                ] : [
                    ("Run Linux task", "Inspect workspace files, disk layout, and report a quick status.", "sparkles"),
                    ("Search & summarize", "Look up best practices for mobile API caching and summarize.", "magnifyingglass"),
                    ("Clean CSV data", "Parse a CSV in workspace and generate a clean summary report.", "tablecells"),
                    ("Build quick UI", "Create a clean responsive HTML landing card and preview it.", "doc.badge.gearshape"),
                ]
            }
            return isFa ? [
                ("کدنویسی چابک", "یک کامپوننت مدرن و آماده استفاده با توضیحات کوتاه بنویس.", "bolt"),
                ("طرح تحقیق", "ساختار یک مقاله یا گزارش پژوهشی کامل را مرحله‌به‌مرحله بچین.", "list.number"),
                ("ساخت تصویر و ادیت", "یک آیکون هندسی مینیمال آبی‌رنگ روی پس‌زمینه تیره طراحی کن.", "wand.and.stars"),
                ("نوشتن ایمیل حرفه‌ای", "یک ایمیل رسمی و کوتاه برای پیگیری همکاری تجاری تنظیم کن.", "envelope"),
            ] : [
                ("Fast coding", "Write a clean, reusable component with minimal dependencies.", "bolt"),
                ("Research outline", "Outline a concise, well-structured technical research report.", "list.number"),
                ("Design an image", "Generate a clean geometric minimal icon on a dark background.", "wand.and.stars"),
                ("Polish email", "Rewrite a draft into a crisp, confident professional email.", "envelope"),
            ]
        }
        // Jeff 4.0 Lite
        if isDo {
            return isFa ? [
                ("مدیریت فایل‌ها", "لیست فایل‌های فضای کاری را مرتب کن و پوشه‌بندی تمیز بساز.", "folder"),
                ("اسکریپت سریع", "یک اسکریپت کوتاه شل برای تغییر نام دسته‌ای فایل‌ها بنویس و اجرا کن.", "sparkles"),
                ("خلاصه سریع وب", "محتوای یک لینک را بخوان و ۳ نکته اصلی‌اش را بنویس.", "link"),
                ("یادداشت ساختاریافته", "متن نامرتب را به یک فایل Markdown منظم تبدیل کن.", "note.text"),
            ] : [
                ("Organize files", "List workspace files and organize them into clean folders.", "folder"),
                ("Quick shell script", "Write and run a quick script to batch-rename files cleanly.", "sparkles"),
                ("Quick web digest", "Fetch a page and extract the top 3 key points.", "link"),
                ("Clean notes", "Convert rough notes into a tidy Markdown file in workspace.", "note.text"),
            ]
        }
        return isFa ? [
            ("پاسخ سریع", "تفاوت REST و WebSocket را خیلی ساده و در ۵ خط توضیح بده.", "bolt.fill"),
            ("ترجمه روان", "این پیام را با لحن طبیعی و حرفه‌ای به انگلیسی ترجمه کن.", "character.bubble"),
            ("خلاصه‌سازی متن", "این متن طولانی را در چند بولت کوتاه و کاربردی جمع‌بندی کن.", "text.alignleft"),
            ("ایده و نگارش", "۵ تیتر خلاقانه برای معرفی یک اپلیکیشن هوش مصنوعی پیشنهاد بده.", "lightbulb"),
        ] : [
            ("Quick answer", "Explain REST vs WebSockets simply in 5 crisp lines.", "bolt.fill"),
            ("Smooth translation", "Translate a paragraph into natural, polished English.", "character.bubble"),
            ("Summarize text", "Condense a long message into short actionable bullets.", "text.alignleft"),
            ("Draft & ideate", "Suggest 5 sharp headlines for launching an AI assistant app.", "lightbulb"),
        ]
    }
}

// MARK: - Streaming /v1/files Upload Client

enum JeffFileUploadError: LocalizedError {
    case unsupportedType(String)
    case tooLarge(String)
    case notAuthenticated
    case invalidEndpoint
    case serverError(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unsupportedType(let msg), .tooLarge(let msg), .serverError(_, let msg):
            return msg
        case .notAuthenticated:
            return JeffL10n.isPersian ? "لطفاً ابتدا وارد حساب کاربری خود شوید." : "Please sign in to upload files."
        case .invalidEndpoint:
            return JeffL10n.isPersian ? "آدرس سرور نامعتبر است." : "Invalid upload server endpoint."
        case .invalidResponse:
            return JeffL10n.isPersian ? "پاسخ نامعتبر از سرور دریافت شد." : "Invalid response from server."
        }
    }
}

struct JeffUploadedFileResult: Sendable {
    let fileId: String
    let bytes: Int
    let filename: String
}

final class JeffFileUploadClient: NSObject, URLSessionTaskDelegate, URLSessionDataDelegate, @unchecked Sendable {
    static let shared = JeffFileUploadClient()

    static let maxVideoBytes: Int64 = 128 * 1024 * 1024
    static let maxAudioBytes: Int64 = 25 * 1024 * 1024
    static let maxImageBytes: Int64 = 20 * 1024 * 1024
    static let maxDocBytes: Int64 = 50 * 1024 * 1024

    static let videoExts: Set<String> = ["mp4", "mov", "webm", "mkv", "m4v"]
    static let audioExts: Set<String> = ["mp3", "wav", "m4a", "ogg", "aac", "flac"]
    static let imageExts: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "heic", "heif"]
    static let docExts: Set<String> = ["pdf", "docx", "xlsx", "pptx", "txt", "csv", "py", "json", "md", "log"]
    static let blockedExts: Set<String> = ["exe", "dll", "apk", "sh", "bat", "cmd", "msi", "ps1", "vbs", "scr", "jar", "com", "pif", "svg"]

    private static let allowedHosts: Set<String> = ["api.jefflab.ir", "jefflab.ir", "www.jefflab.ir"]
    private static let fileIdRegex = try! NSRegularExpression(pattern: "^file[-_][A-Za-z0-9_-]{4,128}$")

    private let lock = NSLock()
    private var session: URLSession!
    private var activeTasks: [UUID: URLSessionUploadTask] = [:]
    private var taskToAttachment: [Int: UUID] = [:]
    private var progressCallbacks: [Int: (Double) -> Void] = [:]
    private var responseBuffers: [Int: Data] = [:]
    private var tempBodyFiles: [Int: URL] = [:]
    private var continuations: [Int: CheckedContinuation<JeffUploadedFileResult, Error>] = [:]

    private override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 60
        cfg.timeoutIntervalForResource = 600
        cfg.waitsForConnectivity = true
        self.session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }

    static func classifyKind(fileName: String, contentType: UTType? = nil) -> InputAttachment.Kind {
        let ext = (fileName as NSString).pathExtension.lowercased()
        if imageExts.contains(ext) || contentType?.conforms(to: .image) == true { return .image }
        if videoExts.contains(ext) || contentType?.conforms(to: .movie) == true || contentType?.conforms(to: .video) == true { return .video }
        if audioExts.contains(ext) || contentType?.conforms(to: .audio) == true { return .audio }
        return .document
    }

    static func shouldUploadToJeffFiles(fileName: String, kind: InputAttachment.Kind) -> Bool {
        if kind == .image { return false }
        let ext = (fileName as NSString).pathExtension.lowercased()
        if kind == .video || kind == .audio { return true }
        return docExts.contains(ext) || blockedExts.contains(ext)
    }

    static func inferMimeType(fileName: String, kind: InputAttachment.Kind? = nil) -> String {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "mp4", "m4v": return "video/mp4"
        case "mov": return "video/quicktime"
        case "webm": return "video/webm"
        case "mkv": return "video/x-matroska"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "m4a": return "audio/mp4"
        case "ogg": return "audio/ogg"
        case "aac": return "audio/aac"
        case "flac": return "audio/flac"
        case "pdf": return "application/pdf"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xlsx": return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case "pptx": return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        case "txt", "log", "md": return "text/plain"
        case "csv": return "text/csv"
        case "py": return "text/x-python"
        case "json": return "application/json"
        case "png": return "image/png"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "jpg", "jpeg": return "image/jpeg"
        default:
            if let ut = UTType(filenameExtension: ext), let m = ut.preferredMIMEType { return m }
            if kind == .video { return "video/mp4" }
            if kind == .audio { return "audio/mpeg" }
            return "application/octet-stream"
        }
    }

    static func sanitizeFilename(_ raw: String) -> String {
        let base = (raw as NSString).lastPathComponent
        let cleaned = base.unicodeScalars.filter { scalar in
            let v = scalar.value
            return v >= 0x20 && v != 0x7F && v != 0x22 && v != 0x5C && v != 0x3B && v != 0x2F
        }
        let s = String(String.UnicodeScalarView(cleaned)).trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "upload.bin" }
        return s.count > 120 ? String(s.prefix(120)) : s
    }

    static func validateForUpload(fileURL: URL, fileName: String, kind: InputAttachment.Kind) throws -> Int64 {
        let ext = (fileName as NSString).pathExtension.lowercased()
        if blockedExts.contains(ext) {
            throw JeffFileUploadError.unsupportedType(
                JeffL10n.isPersian ? "فرمت فایل انتخاب‌شده پشتیبانی نمی‌شود." : "This file format is not supported."
            )
        }
        let attrSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.int64Value
        let resSize = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        let fsz: Int64 = attrSize ?? resSize ?? 0
        if fsz <= 0 {
            throw JeffFileUploadError.unsupportedType(
                JeffL10n.isPersian ? "فایل انتخاب‌شده خالی یا غیرقابل خواندن است." : "Selected file is empty or unreadable."
            )
        }
        switch kind {
        case .video:
            if !videoExts.contains(ext) && !ext.isEmpty {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت ویدیو پشتیبانی نمی‌شود (mp4, mov, webm, mkv)." : "Unsupported video format."
                )
            }
            if fsz > maxVideoBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای ویدیو ۱۲۸ مگابایت است." : "Maximum video size is 128 MB."
                )
            }
        case .audio:
            if !audioExts.contains(ext) && !ext.isEmpty {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت صوت پشتیبانی نمی‌شود (mp3, wav, m4a, ogg, aac, flac)." : "Unsupported audio format."
                )
            }
            if fsz > maxAudioBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای فایل صوتی ۲۵ مگابایت است." : "Maximum audio size is 25 MB."
                )
            }
        case .image:
            if fsz > maxImageBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای تصویر ۲۰ مگابایت است." : "Maximum image size is 20 MB."
                )
            }
        case .document:
            if !docExts.contains(ext) {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت فایل پشتیبانی نمی‌شود." : "Unsupported file format."
                )
            }
            if fsz > maxDocBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای سند ۵۰ مگابایت است." : "Maximum document size is 50 MB."
                )
            }
        }
        return fsz
    }

    private static func allowedEndpointURL(baseUrl: String, pathSuffix: String) -> URL? {
        let trimmed = baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl
        let root = trimmed.hasSuffix("/v1") ? trimmed : "\(trimmed)/v1"
        guard let url = URL(string: "\(root)\(pathSuffix)"),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              allowedHosts.contains(host) else {
            return nil
        }
        return url
    }

    private static func isValidFileId(_ fid: String) -> Bool {
        let range = NSRange(location: 0, length: fid.utf16.count)
        return fileIdRegex.firstMatch(in: fid, options: [], range: range) != nil
    }

    private static func buildStreamingMultipartFile(
        sourceURL: URL,
        safeName: String,
        mimeType: String,
        boundary: String
    ) throws -> URL {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("jeff_up_\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: tempURL.path, contents: nil, attributes: nil)
        let outHandle = try FileHandle(forWritingTo: tempURL)
        defer { try? outHandle.close() }

        var head = Data()
        head.append("--\(boundary)\r\n".data(using: .utf8)!)
        head.append("Content-Disposition: form-data; name=\"purpose\"\r\n\r\nuser_data\r\n".data(using: .utf8)!)
        head.append("--\(boundary)\r\n".data(using: .utf8)!)
        head.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\n".data(using: .utf8)!)
        head.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        try outHandle.write(contentsOf: head)

        let inHandle = try FileHandle(forReadingFrom: sourceURL)
        defer { try? inHandle.close() }
        let chunkSize = 256 * 1024
        while true {
            let chunk: Data? = autoreleasepool { () -> Data? in
                try? inHandle.read(upToCount: chunkSize)
            }
            guard let data = chunk, !data.isEmpty else { break }
            try outHandle.write(contentsOf: data)
        }

        let tail = "\r\n--\(boundary)--\r\n".data(using: .utf8)!
        try outHandle.write(contentsOf: tail)
        return tempURL
    }

    func upload(
        attachmentId: UUID,
        fileURL: URL,
        fileName: String,
        kind: InputAttachment.Kind,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> JeffUploadedFileResult {
        guard let creds = JeffLabAuthManager.uploadCredentialsIfAllowed() else {
            throw JeffFileUploadError.notAuthenticated
        }
        guard let endpoint = Self.allowedEndpointURL(baseUrl: creds.baseUrl, pathSuffix: "/files") else {
            throw JeffFileUploadError.invalidEndpoint
        }
        _ = try Self.validateForUpload(fileURL: fileURL, fileName: fileName, kind: kind)
        let safeName = Self.sanitizeFilename(fileName)
        let mime = Self.inferMimeType(fileName: safeName, kind: kind)
        let boundary = "JeffLab-\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"

        let bodyFileURL = try await Task.detached(priority: .utility) {
            try Self.buildStreamingMultipartFile(
                sourceURL: fileURL, safeName: safeName, mimeType: mime, boundary: boundary
            )
        }.value

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(creds.apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(JeffLabAuthManager.preferredAcceptLanguage(), forHTTPHeaderField: "Accept-Language")
        req.setValue(JeffLabUserAgent.default, forHTTPHeaderField: "User-Agent")

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { cont in
                let task = self.session.uploadTask(with: req, fromFile: bodyFileURL)
                let tid = task.taskIdentifier
                self.lock.lock()
                if let prev = self.activeTasks[attachmentId] {
                    prev.cancel()
                }
                self.activeTasks[attachmentId] = task
                self.taskToAttachment[tid] = attachmentId
                self.progressCallbacks[tid] = onProgress
                self.responseBuffers[tid] = Data()
                self.tempBodyFiles[tid] = bodyFileURL
                self.continuations[tid] = cont
                self.lock.unlock()
                task.resume()
            }
        } onCancel: {
            self.cancel(attachmentId: attachmentId)
        }
    }

    func cancel(attachmentId: UUID) {
        lock.lock()
        let task = activeTasks.removeValue(forKey: attachmentId)
        lock.unlock()
        task?.cancel()
    }

    func deleteRemoteFile(fileId: String) {
        guard Self.isValidFileId(fileId),
              let creds = JeffLabAuthManager.uploadCredentialsIfAllowed(),
              let endpoint = Self.allowedEndpointURL(baseUrl: creds.baseUrl, pathSuffix: "/files/\(fileId)") else {
            return
        }
        var req = URLRequest(url: endpoint)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(creds.apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue(JeffLabUserAgent.default, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { _, _, _ in }.resume()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let ratio = max(0.0, min(0.99, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
        lock.lock()
        let cb = progressCallbacks[task.taskIdentifier]
        lock.unlock()
        cb?(ratio)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        responseBuffers[dataTask.taskIdentifier, default: Data()].append(data)
        lock.unlock()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let tid = task.taskIdentifier
        lock.lock()
        let attId = taskToAttachment.removeValue(forKey: tid)
        if let attId, activeTasks[attId]?.taskIdentifier == tid {
            activeTasks.removeValue(forKey: attId)
        }
        let cb = progressCallbacks.removeValue(forKey: tid)
        let data = responseBuffers.removeValue(forKey: tid) ?? Data()
        let tmpURL = tempBodyFiles.removeValue(forKey: tid)
        let cont = continuations.removeValue(forKey: tid)
        lock.unlock()

        if let tmpURL {
            try? FileManager.default.removeItem(at: tmpURL)
        }
        guard let cont else { return }
        if let error {
            cont.resume(throwing: error)
            return
        }
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let jsonObj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if (200...299).contains(status) {
            let rawId = (jsonObj?["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard Self.isValidFileId(rawId) else {
                cont.resume(throwing: JeffFileUploadError.invalidResponse)
                return
            }
            let bytes = (jsonObj?["bytes"] as? Int) ?? 0
            let fn = (jsonObj?["filename"] as? String) ?? ""
            cb?(1.0)
            cont.resume(returning: JeffUploadedFileResult(fileId: rawId, bytes: bytes, filename: fn))
        } else {
            let errObj = jsonObj?["error"] as? [String: Any]
            let serverMsg = (errObj?["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let errCode = (errObj?["code"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if status == 401 || errCode.lowercased() == "invalid_api_key" {
                let reasonText = serverMsg.isEmpty ? nil : serverMsg
                Task { @MainActor in
                    JeffLabAuthManager.shared.handleSessionExpired(reason: reasonText)
                }
            }
            let fallback: String = {
                switch status {
                case 401: return JeffErrorPresenter.fallbackMessage(for: .auth)
                case 402: return JeffErrorPresenter.fallbackMessage(for: .insufficientQuota)
                case 403: return JeffErrorPresenter.fallbackMessage(for: .planLimit)
                case 413: return JeffErrorPresenter.fallbackMessage(for: .fileTooLarge)
                case 415: return JeffErrorPresenter.fallbackMessage(for: .unsupportedMedia)
                case 429: return JeffErrorPresenter.fallbackMessage(for: .rateLimit)
                case 507: return JeffErrorPresenter.fallbackMessage(for: .storageFull)
                case 502, 503: return JeffErrorPresenter.fallbackMessage(for: .server)
                default: return JeffL10n.isPersian ? "آپلود فایل ناموفق بود (کد \(status))." : "File upload failed (HTTP \(status))."
                }
            }()
            let bodyMsg = serverMsg.isEmpty ? fallback : serverMsg
            let tagged = JeffErrorPresenter.encode(status: status, code: errCode, message: bodyMsg)
            cont.resume(throwing: JeffFileUploadError.serverError(status, tagged))
        }
    }
}

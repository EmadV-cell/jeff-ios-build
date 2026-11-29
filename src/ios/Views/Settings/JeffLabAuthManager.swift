import Foundation
import Security
import SwiftUI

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
            loading = false
            authenticated = false
            startupErrorType = .none
            startupErrorMessage = nil
            return false
        }

        if !silent {
            initialized = true
            hasSavedSession = true
            loading = true
            lastError = nil
            startupErrorType = .none
            startupErrorMessage = nil
        }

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
                if !silent {
                    let detail = obj?["detail"] as? String
                    let (errType, errMsg) = classifyHttpStatus(code, detail: detail)
                    loading = false
                    lastError = errMsg
                    startupErrorType = errType
                    startupErrorMessage = errMsg
                }
                return false
            }

            return await applyBootstrap(json)
        } catch {
            if !silent {
                let (errType, errMsg) = classifyError(error)
                loading = false
                lastError = errMsg
                startupErrorType = errType
                startupErrorMessage = errMsg
            }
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

        var parsedWallet: JeffWalletInfo? = nil
        if let w = data["wallet"] as? [String: Any] {
            let toman: Int64
            if let n = w["balance_toman"] as? NSNumber {
                toman = n.int64Value
            } else {
                toman = 0
            }
            let usd = (w["balance_usd"] as? NSNumber)?.doubleValue ?? 0.0
            let energy = min(100, max(0, (w["energy_percent"] as? NSNumber)?.intValue ?? 0))
            let conc = max(1, (w["allowed_concurrency"] as? NSNumber)?.intValue ?? 1)
            parsedWallet = JeffWalletInfo(
                balanceUsd: usd,
                balanceToman: toman,
                balanceDisplay: (w["balance_display"] as? String) ?? "۰ تومان",
                energyPercent: energy,
                isPaidCustomer: (w["is_paid_customer"] as? Bool) ?? false,
                apiAccessEnabled: (w["api_access_enabled"] as? Bool) ?? true,
                allowedConcurrency: conc,
                validityLabel: (w["validity_label"] as? String) ?? "",
                expiresAtJalali: (w["expires_at_jalali"] as? String) ?? ""
            )
        }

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
                let disp = ((item["display_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                    ?? ((item["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                    ?? id
                let ctx = (item["context_length"] as? NSNumber)?.intValue ?? (item["context_window"] as? NSNumber)?.intValue
                let maxOut = (item["max_output_tokens"] as? NSNumber)?.intValue ?? (item["max_tokens"] as? NSNumber)?.intValue
                return JeffRemoteModel(id: id, name: disp, contextLength: ctx, maxOutputTokens: maxOut)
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
        return order.compactMap { byId[$0] }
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

        let targetGroup = ModelGroup(
            id: JEFF_DEFAULT_GROUP_ID,
            name: "Jeff",
            memberEntryIds: entryIds,
            strategy: .fallback,
            fallbackStrategy: .limited
        )
        if !entryIds.isEmpty {
            if store.config.modelGroups.contains(where: { $0.id == JEFF_DEFAULT_GROUP_ID }) {
                store.updateGroup(targetGroup, orderReason: "jeff-sync")
            } else {
                store.addGroup(targetGroup)
            }
            store.defaultPrimaryGroupId = JEFF_DEFAULT_GROUP_ID
        } else if store.config.modelGroups.contains(where: { $0.id == JEFF_DEFAULT_GROUP_ID }) {
            store.updateGroup(targetGroup, orderReason: "jeff-sync")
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

    func fetchPricingQuote(toman: Int64? = nil, usd: Double? = nil, lang: String = "en") async -> Result<JeffPricingQuote, JeffAuthError> {
        let normLang = lang.lowercased().hasPrefix("fa") ? "fa" : "en"
        var items: [URLQueryItem] = [
            URLQueryItem(name: "lang", value: normLang),
            URLQueryItem(name: "_t", value: "\(Int(Date().timeIntervalSince1970 * 1000))"),
        ]
        if let toman, toman > 0 {
            items.insert(URLQueryItem(name: "toman", value: "\(toman)"), at: 0)
        } else if let usd, usd > 0 {
            items.insert(URLQueryItem(name: "usd", value: String(format: "%.2f", usd)), at: 0)
        }
        var comps = URLComponents(string: "\(JEFF_SITE_ORIGIN)/api/v1/pricing/quote")
        comps?.queryItems = items
        guard let url = comps?.url else {
            return .failure(JeffAuthError(message: "Invalid quote URL"))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        let tok = sessionToken
        if !tok.isEmpty {
            req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization")
        }
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            guard (200...299).contains(code), (obj["ok"] as? Bool) == true else {
                let detail = (obj["detail"] as? String) ?? "خطا در دریافت قیمت‌های زنده."
                return .failure(JeffAuthError(message: detail))
            }
            let limits = obj["limits"] as? [String: Any] ?? [:]
            let presets = obj["presets"] as? [String: Any] ?? [:]
            let qObj = obj["quote"] as? [String: Any] ?? [:]
            let capsObj = obj["capacities"] as? [String: Any] ?? [:]
            let tierObj = capsObj["unlocked_tier"] as? [String: Any] ?? [:]

            func int64Val(_ d: [String: Any], _ k: String, _ fb: Int64 = 0) -> Int64 {
                (d[k] as? NSNumber)?.int64Value ?? fb
            }
            func intVal(_ d: [String: Any], _ k: String, _ fb: Int = 0) -> Int {
                (d[k] as? NSNumber)?.intValue ?? fb
            }

            let rawPlans = obj["subscription_plans"] as? [[String: Any]] ?? []
            let plans: [JeffPricingPlan] = rawPlans.map { p in
                let est = p["estimates"] as? [String: Any] ?? [:]
                let rawDynModels = est["models"] as? [[String: Any]] ?? []
                let dynEstimates: [JeffPlanModelEstimate] = rawDynModels.compactMap { mo in
                    guard let mk = (mo["model_key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !mk.isEmpty else {
                        return nil
                    }
                    let dn = ((mo["display_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? mk
                    return JeffPlanModelEstimate(
                        modelKey: mk,
                        displayName: dn,
                        estimatedCount: intVal(mo, "estimated_count", 0),
                        shortUnit: (mo["short_unit"] as? String) ?? ""
                    )
                }
                return JeffPricingPlan(
                    planKey: (p["plan_key"] as? String) ?? "",
                    usd: intVal(p, "usd", 0),
                    concurrency: intVal(p, "concurrency", 1),
                    isPopular: (p["is_popular"] as? Bool) ?? false,
                    validityLabel: (p["validity_label"] as? String) ?? "",
                    subtotalToman: int64Val(p, "subtotal_toman", 0),
                    taxToman: int64Val(p, "tax_toman", 0),
                    payableToman: int64Val(p, "payable_toman", 0),
                    clearMessages: intVal(est, "clear_messages", 0),
                    deepTasks: intVal(est, "deep_tasks", 0),
                    maxAnalyses: intVal(est, "max_analyses", 0),
                    modelEstimates: dynEstimates
                )
            }

            let rawCaps = capsObj["models_list"] as? [[String: Any]] ?? []
            let caps: [JeffModelCapacity] = rawCaps.map { m in
                let mk = (m["model_key"] as? String) ?? ""
                return JeffModelCapacity(
                    modelKey: mk,
                    displayName: (m["display_name"] as? String) ?? mk,
                    badge: (m["badge"] as? String) ?? "",
                    estimatedCount: intVal(m, "estimated_count", 0),
                    shortUnit: (m["short_unit"] as? String) ?? "",
                    description: (m["description"] as? String) ?? ""
                )
            }

            let sub = int64Val(qObj, "subtotal_toman", int64Val(qObj, "input_toman", 0))
            return .success(JeffPricingQuote(
                minToman: int64Val(limits, "min_toman", 275_000),
                maxToman: int64Val(limits, "max_toman", 500_000_000),
                subtotalToman: sub,
                creditedToman: int64Val(qObj, "credited_toman", sub),
                taxToman: int64Val(qObj, "tax_toman", 0),
                payableToman: int64Val(qObj, "payable_toman", sub),
                validityLabel: (qObj["validity_label"] as? String) ?? "",
                unlockedTierName: (tierObj["tier_name"] as? String) ?? "",
                unlockedConcurrency: intVal(tierObj, "allowed_concurrency", 1),
                presetMin3: int64Val(presets, "min_3_usd_toman", 0),
                presetStarter5: int64Val(presets, "starter_5_usd_toman", 0),
                presetPro15: int64Val(presets, "pro_15_usd_toman", 0),
                presetCustom25: int64Val(presets, "custom_25_usd_toman", 0),
                presetSuper35: int64Val(presets, "super_35_usd_toman", 0),
                presetUltra70: int64Val(presets, "ultra_70_usd_toman", 0),
                plans: plans,
                capacities: caps
            ))
        } catch {
            return .failure(JeffAuthError(message: classifyError(error).1))
        }
    }

    func createAppPaymentOrder(planKey: String? = nil, amountToman: Int64? = nil, idempotencyKey: String = UUID().uuidString.lowercased()) async -> Result<JeffPaymentOrderResult, JeffAuthError> {
        let tok = sessionToken
        guard !tok.isEmpty else {
            return .failure(JeffAuthError(message: "ابتدا وارد حساب کاربری شوید."))
        }
        var body: [String: Any] = [
            "source": "app",
            "return_origin": "ir.jefflab.app://payment/callback",
            "idempotency_key": idempotencyKey,
        ]
        if let planKey, !planKey.isEmpty {
            body["plan_key"] = planKey.lowercased()
        } else if let amountToman, amountToman > 0 {
            body["amount_toman"] = amountToman
        } else {
            return .failure(JeffAuthError(message: "مبلغ یا بسته معتبر انتخاب نشده است."))
        }

        do {
            let req = try makeJSONRequest(path: "/api/v1/payment/create", method: "POST", body: body, bearer: tok)
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let payUrlStr = (obj["payment_url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let orderId = (obj["order_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard (200...299).contains(code),
                  (obj["ok"] as? Bool) == true,
                  !orderId.isEmpty,
                  let safeUrl = isSafeJeffPaymentURL(payUrlStr) else {
                let detail = (obj["detail"] as? String) ?? "خطا در ایجاد صورت‌حساب بانکی."
                return .failure(JeffAuthError(message: detail))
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
        let msg = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if msg.isEmpty { return false }
        let lower = msg.lowercased()
        if lower.contains("insufficient_quota") || lower.contains("insufficient") || lower.contains("402")
            || lower.contains("payment required") || lower.contains("topup") || lower.contains("top up") {
            return true
        }
        if msg.contains("اعتبار") || msg.contains("کیف پول") || msg.contains("شارژ") {
            return true
        }
        if msg.contains("موجودی") && (msg.contains("کافی") || msg.contains("پایان") || msg.contains("تمام")) {
            return true
        }
        return false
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

struct JeffPlanModelEstimate: Identifiable, Equatable {
    var id: String { modelKey }
    let modelKey: String
    let displayName: String
    let estimatedCount: Int
    let shortUnit: String
}

struct JeffPricingPlan: Identifiable, Equatable {
    var id: String { planKey }
    let planKey: String
    let usd: Int
    let concurrency: Int
    let isPopular: Bool
    let validityLabel: String
    let subtotalToman: Int64
    let taxToman: Int64
    let payableToman: Int64
    let clearMessages: Int
    let deepTasks: Int
    let maxAnalyses: Int
    var modelEstimates: [JeffPlanModelEstimate] = []
}

struct JeffModelCapacity: Identifiable, Equatable {
    var id: String { modelKey }
    let modelKey: String
    let displayName: String
    let badge: String
    let estimatedCount: Int
    let shortUnit: String
    let description: String
}

struct JeffPricingQuote: Equatable {
    let minToman: Int64
    let maxToman: Int64
    let subtotalToman: Int64
    let creditedToman: Int64
    let taxToman: Int64
    let payableToman: Int64
    let validityLabel: String
    let unlockedTierName: String
    let unlockedConcurrency: Int
    let presetMin3: Int64
    let presetStarter5: Int64
    let presetPro15: Int64
    let presetCustom25: Int64
    let presetSuper35: Int64
    let presetUltra70: Int64
    let plans: [JeffPricingPlan]
    let capacities: [JeffModelCapacity]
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

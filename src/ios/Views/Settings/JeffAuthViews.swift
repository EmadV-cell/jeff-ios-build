import SwiftUI
import UIKit
import ImageIO
import Combine

enum JeffL10n {
    static var isPersian: Bool {
        let appLang = UserDefaults.standard.string(forKey: "appLanguage") ?? ""
        if !appLang.isEmpty {
            return appLang.lowercased().hasPrefix("fa")
        }
        return Locale.preferredLanguages.first?.lowercased().hasPrefix("fa") == true
    }

    static func t(_ en: String, fa: String) -> String {
        isPersian ? fa : en
    }

    static func formatBalance(_ wallet: JeffWalletInfo) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.locale = Locale(identifier: isPersian ? "fa_IR" : "en_US")
        let num = nf.string(from: NSNumber(value: wallet.balanceToman)) ?? "\(wallet.balanceToman)"
        return isPersian ? "\(num) تومان" : "\(num) Toman"
    }

    static func formatValidity(_ raw: String) -> String {
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return "" }
        if isPersian { return clean }
        let ascii = normalizeDigits(clean)
        if ascii.contains("نامحدود") && ascii.contains("ادمین") {
            return "Unlimited (Admin)"
        }
        if ascii.contains("نامحدود") || ascii.contains("بدون انقضا") || ascii.contains("دائمی") {
            return "Unlimited"
        }
        if ascii.contains("منقضی") {
            return "Expired"
        }
        let firstNumber: String? = {
            if let range = ascii.range(of: #"[0-9]+"#, options: .regularExpression) {
                return String(ascii[range])
            }
            return nil
        }()
        if ascii.contains("سال"), let n = firstNumber {
            return n == "1" ? "1 Year" : "\(n) Years"
        }
        if ascii.contains("ماه"), let n = firstNumber {
            return n == "1" ? "1 Month" : "\(n) Months"
        }
        if ascii.contains("روز"), let n = firstNumber {
            return n == "1" ? "1 Day" : "\(n) Days"
        }
        let hasPersian = ascii.unicodeScalars.contains { $0.value >= 0x0600 && $0.value <= 0x06FF }
        return hasPersian ? "" : clean
    }

    static func localizeError(_ raw: String?) -> String {
        let msg = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if msg.isEmpty {
            return t("Something went wrong. Please try again.", fa: "مشکلی پیش آمد. لطفاً دوباره تلاش کنید.")
        }
        if isPersian { return msg }
        let hasPersian = msg.unicodeScalars.contains { $0.value >= 0x0600 && $0.value <= 0x06FF }
        guard hasPersian else { return msg }

        if msg.contains("فاصله") || msg.contains("Space") {
            return "Password cannot contain spaces."
        }
        if msg.contains("کیبورد") || msg.contains("فارسی") || msg.contains("ایموجی") {
            return "Password must use English letters, numbers, and standard symbols only (switch keyboard to English)."
        }

        if msg.contains("زمان اتصال") || msg.contains("طول کشید") {
            return "Connection timed out. Please check your internet and try again."
        }
        if msg.contains("امن") || msg.lowercased().contains("ssl") {
            return "Secure connection failed. Please check your device clock or VPN."
        }
        if msg.contains("در دسترس نیست") || msg.contains("بروزرسانی") || msg.contains("شلوغ") {
            return "Jeff server is temporarily unavailable. Please try again shortly."
        }
        if msg.contains("کد") && (msg.contains("نادرست") || msg.contains("اشتباه") || msg.contains("منقضی") || msg.contains("نامعتبر")) {
            return "Invalid or expired verification code."
        }
        if (msg.contains("رمز") || msg.contains("گذرواژه")) && (msg.contains("نادرست") || msg.contains("اشتباه") || msg.contains("نامعتبر") || msg.contains("صحیح نیست")) {
            return "Incorrect email or password."
        }
        if msg.contains("ایمیل") && (msg.contains("تکراری") || msg.contains("ثبت") || msg.contains("وجود")) {
            return "This email is already registered."
        }
        if msg.contains("یافت") || msg.contains("پیدا") {
            return "Account not found."
        }
        if msg.contains("مسدود") || msg.contains("بن") {
            return "Your account has been suspended."
        }
        if msg.contains("محدودیت") || msg.contains("تعداد") || msg.contains("صبر") {
            return "Too many attempts. Please wait a moment and try again."
        }
        if msg.contains("اینترنت") || msg.contains("شبکه") || msg.contains("اتصال") {
            return "Unable to reach Jeff servers. Please check your internet connection."
        }
        return "Something went wrong. Please try again."
    }

    static func normalizeDigits(_ raw: String) -> String {
        var out = ""
        out.reserveCapacity(raw.count)
        for scalar in raw.unicodeScalars {
            let v = scalar.value
            if v >= 0x06F0 && v <= 0x06F9 {
                out.append(Character(UnicodeScalar(48 + (v - 0x06F0))!))
            } else if v >= 0x0660 && v <= 0x0669 {
                out.append(Character(UnicodeScalar(48 + (v - 0x0660))!))
            } else if scalar == "/" {
                out.append("-")
            } else {
                out.append(Character(scalar))
            }
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValidBirthDate(_ raw: String) -> Bool {
        let norm = normalizeDigits(raw)
        let parts = norm.split(separator: "-")
        guard parts.count == 3,
              parts[0].count == 4,
              let y = Int(parts[0]),
              let mo = Int(parts[1]),
              let d = Int(parts[2]),
              (1...12).contains(mo),
              (1...31).contains(d) else {
            return false
        }
        if (1300...1405).contains(y) {
            return d <= (mo <= 6 ? 31 : 30)
        }
        return (1920...2026).contains(y)
    }

    struct PasswordStrengthEval {
        let hasMinLen: Bool
        let hasMaxLen: Bool
        let hasSpace: Bool
        let hasNonAscii: Bool
        let hasLatinLetter: Bool
        let hasAsciiDigit: Bool
        let hasSpecial: Bool
        let score: Int
        var hasInvalidChars: Bool { hasSpace || hasNonAscii }
        var isAsciiStandard: Bool { !hasSpace && !hasNonAscii }
        var isValid: Bool { hasMinLen && hasMaxLen && isAsciiStandard && hasLatinLetter && hasAsciiDigit }
    }

    static func hasInvalidPasswordChars(_ pw: String) -> Bool {
        pw.unicodeScalars.contains { s in
            CharacterSet.whitespacesAndNewlines.contains(s) || s.value < 0x21 || s.value > 0x7E
        }
    }

    static func evaluatePassword(_ pw: String) -> PasswordStrengthEval {
        let scalars = pw.unicodeScalars
        let hasMinLen = pw.count >= 8
        let hasMaxLen = pw.count <= 128
        let hasSpace = scalars.contains { CharacterSet.whitespacesAndNewlines.contains($0) }
        let hasNonAscii = scalars.contains { !CharacterSet.whitespacesAndNewlines.contains($0) && ($0.value < 0x21 || $0.value > 0x7E) }
        let hasLatinLetter = scalars.contains { ($0.value >= 97 && $0.value <= 122) || ($0.value >= 65 && $0.value <= 90) }
        let hasAsciiDigit = scalars.contains { $0.value >= 48 && $0.value <= 57 }
        let hasSpecial = scalars.contains { v in
            let x = v.value
            return (x >= 0x21 && x <= 0x7E) && !(x >= 65 && x <= 90) && !(x >= 97 && x <= 122) && !(x >= 48 && x <= 57)
        }
        var score = 0
        if !pw.isEmpty {
            if hasSpace || hasNonAscii {
                score = 1
            } else {
                if hasMinLen { score += 1 }
                if hasLatinLetter && hasAsciiDigit { score += 1 }
                if pw.count >= 10 && hasSpecial { score += 1 }
                if score == 0 { score = 1 }
            }
        }
        return PasswordStrengthEval(
            hasMinLen: hasMinLen,
            hasMaxLen: hasMaxLen,
            hasSpace: hasSpace,
            hasNonAscii: hasNonAscii,
            hasLatinLetter: hasLatinLetter,
            hasAsciiDigit: hasAsciiDigit,
            hasSpecial: hasSpecial,
            score: max(0, min(3, score))
        )
    }

    static func validatePasswordError(_ pw: String) -> String? {
        let ev = evaluatePassword(pw)
        if !ev.hasMinLen {
            return t(
                "Password must be at least 8 characters with English letters and numbers.",
                fa: "رمز عبور باید حداقل ۸ کاراکتر باشد."
            )
        }
        if !ev.hasMaxLen {
            return t("Password is too long (max 128 characters).", fa: "طول رمز عبور بیش از حد مجاز است.")
        }
        if ev.hasSpace {
            return t("Password cannot contain spaces.", fa: "رمز عبور نباید شامل فاصله (Space) باشد.")
        }
        if ev.hasNonAscii {
            return t(
                "Password must use English letters, numbers, and standard symbols only (switch keyboard to English).",
                fa: "رمز عبور فقط باید شامل حروف انگلیسی، اعداد انگلیسی و علائم خاص باشد (حروف فارسی و ایموجی مجاز نیست)."
            )
        }
        if !ev.hasLatinLetter || !ev.hasAsciiDigit {
            return t(
                "Password must combine English letters (A-Z) and numbers (0-9).",
                fa: "رمز عبور باید ترکیبی از حروف انگلیسی و اعداد انگلیسی باشد."
            )
        }
        return nil
    }

    static func isStrongPassword(_ pw: String) -> Bool {
        evaluatePassword(pw).isValid
    }
}

private let jeffAccentBlue = Color(red: 0x8A / 255.0, green: 0xB4 / 255.0, blue: 0xF8 / 255.0)
private let jeffErrorRed = Color(red: 0xF2 / 255.0, green: 0x8B / 255.0, blue: 0x82 / 255.0)


// === JEFF_CINEMATIC_INTRO_START ===
private struct JeffRealWorldCue: Identifiable, Equatable {
    let id: Int
    let tagEn: String
    let tagFa: String
    let titleEn: String
    let titleFa: String
    let descEn: String
    let descFa: String

    static let all: [JeffRealWorldCue] = [
        JeffRealWorldCue(
            id: 0,
            tagEn: "Automation & Execution",
            tagFa: "اتوماسیون و اجرای واقعی",
            titleEn: "Built for real-world action",
            titleFa: "ساخته‌شده برای اجرای کارهای واقعی",
            descEn: "Runs commands, organizes files, and automates multi-step workflows.",
            descFa: "ابزارها را اجرا می‌کند، فایل‌ها را مدیریت می‌کند و تسک‌های چندمرحله‌ای را پیش می‌برد."
        ),
        JeffRealWorldCue(
            id: 1,
            tagEn: "Software Engineering",
            tagFa: "برنامه‌نویسی حرفه‌ای",
            titleEn: "Write, debug, and ship code",
            titleFa: "کدنویسی، دیباگ و تحویل سریع پروژه",
            descEn: "Reads your project, fixes bugs, and builds production features end to end.",
            descFa: "کدها را تحلیل می‌کند، خطاها را می‌گیرد و فیچرهای واقعی را تا انتها پیاده می‌کند."
        ),
        JeffRealWorldCue(
            id: 2,
            tagEn: "Markets & Analytics",
            tagFa: "تحلیل بازار و داده",
            titleEn: "Turn raw data into clarity",
            titleFa: "تبدیل داده‌های پیچیده به تصمیم شفاف",
            descEn: "Analyzes market charts, trends, and structured datasets in seconds.",
            descFa: "نمودارهای بازار، روندها و داده‌های تحلیلی را در چند ثانیه جمع‌بندی می‌کند."
        ),
        JeffRealWorldCue(
            id: 3,
            tagEn: "Teams & Strategy",
            tagFa: "همراه تیم و جلسات",
            titleEn: "From meetings to action plans",
            titleFa: "از جلسه تا برنامه عملیاتی دقیق",
            descEn: "Drafts proposals, summarizes decisions, and prepares executive briefs.",
            descFa: "صورت‌جلسات را خلاصه می‌کند، پروپوزال می‌نویسد و نقشه راه دقیق می‌چیند."
        ),
        JeffRealWorldCue(
            id: 4,
            tagEn: "Finance & Accounting",
            tagFa: "دقت مالی و حسابداری",
            titleEn: "Numbers checked with precision",
            titleFa: "محاسبات، جداول و گزارش‌های مالی دقیق",
            descEn: "Reconciles tables, invoices, and financial calculations without friction.",
            descFa: "اعداد، فاکتورها و گزارش‌های مالی را با دقت بالا بررسی و مرتب می‌کند."
        ),
    ]
}

@MainActor
private final class JeffGifPlayerView: UIView {
    @MainActor
    private final class DisplayLinkProxy: NSObject {
        weak var owner: JeffGifPlayerView?
        @objc func step(_ link: CADisplayLink) {
            owner?.onTick(link)
        }
    }

    private let imageView = UIImageView()
    private var source: CGImageSource?
    private var delays: [Double] = []
    private var frameCount: Int = 0
    private var currentIndex: Int = 0
    private var accumulator: Double = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var displayLink: CADisplayLink?
    private var loadedAssetName: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { nil }

    func load(assetName: String) {
        guard loadedAssetName != assetName else { return }
        loadedAssetName = assetName
        stop()

        guard let data = NSDataAsset(name: assetName)?.data,
              let src = CGImageSourceCreateWithData(data as CFData, nil) else {
            return
        }
        let count = CGImageSourceGetCount(src)
        guard count > 0 else { return }

        var frameDelays: [Double] = []
        frameDelays.reserveCapacity(count)
        for i in 0..<count {
            var delay = 0.055
            if let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any],
               let gifProps = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
                if let unclamped = gifProps[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped > 0.01 {
                    delay = unclamped
                } else if let clamped = gifProps[kCGImagePropertyGIFDelayTime] as? Double, clamped > 0.01 {
                    delay = clamped
                }
            }
            frameDelays.append(max(delay, 0.025))
        }

        self.source = src
        self.delays = frameDelays
        self.frameCount = count
        self.currentIndex = 0
        self.accumulator = 0
        self.lastTimestamp = 0

        if let first = CGImageSourceCreateImageAtIndex(src, 0, nil) {
            imageView.image = UIImage(cgImage: first)
        }
        if window != nil {
            start()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            start()
        } else {
            stop()
        }
    }

    func start() {
        guard displayLink == nil, frameCount > 1, source != nil else { return }
        let proxy = DisplayLinkProxy()
        proxy.owner = self
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.step(_:)))
        link.preferredFramesPerSecond = 30
        link.add(to: .main, forMode: .common)
        self.displayLink = link
        self.lastTimestamp = 0
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = 0
    }

    private func onTick(_ link: CADisplayLink) {
        guard let src = source, frameCount > 1 else { return }
        if lastTimestamp == 0 {
            lastTimestamp = link.timestamp
            return
        }
        let dt = min(max(link.timestamp - lastTimestamp, 0), 0.12)
        lastTimestamp = link.timestamp
        accumulator += dt

        var advanced = false
        while accumulator >= delays[currentIndex] {
            accumulator -= delays[currentIndex]
            currentIndex = (currentIndex + 1) % frameCount
            advanced = true
        }
        if advanced, let cg = CGImageSourceCreateImageAtIndex(src, currentIndex, nil) {
            imageView.image = UIImage(cgImage: cg)
        }
    }
}

private struct JeffOfflineGifView: UIViewRepresentable {
    let assetName: String

    func makeUIView(context: Context) -> JeffGifPlayerView {
        let view = JeffGifPlayerView()
        view.load(assetName: assetName)
        return view
    }

    func updateUIView(_ uiView: JeffGifPlayerView, context: Context) {
        uiView.load(assetName: assetName)
    }

    static func dismantleUIView(_ uiView: JeffGifPlayerView, coordinator: ()) {
        uiView.stop()
    }
}

private struct JeffSceneProgressBars: View {
    let count: Int
    let activeIndex: Int
    var activeColor: Color = .white
    var inactiveColor: Color = Color.white.opacity(0.22)

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { idx in
                Capsule()
                    .fill(idx == activeIndex ? activeColor : inactiveColor)
                    .frame(height: 3)
                    .frame(maxWidth: idx == activeIndex ? 44 : 20)
                    .animation(.easeInOut(duration: 0.35), value: activeIndex)
            }
        }
    }
}
// === JEFF_CINEMATIC_INTRO_END ===

// MARK: - 1. Startup Splash & Network Error Gate (Zero Intro Flash)

struct JeffStartupGateView: View {
    @ObservedObject private var auth = JeffLabAuthManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var pulse = false
    @State private var signingOut = false
    @State private var activeCueIdx = 0
    private let cueTimer = Timer.publish(every: 2.35, on: .main, in: .common).autoconnect()

    private var isDark: Bool { colorScheme == .dark }
    private var bgBase: Color {
        isDark
            ? Color(red: 0x05/255, green: 0x06/255, blue: 0x08/255)
            : Color(red: 0xF2/255, green: 0xF2/255, blue: 0xF7/255)
    }
    private var bgTop: Color {
        isDark
            ? Color(red: 0x10/255, green: 0x18/255, blue: 0x27/255)
            : Color(red: 0xE6/255, green: 0xEE/255, blue: 0xFA/255)
    }
    private var bgMid: Color {
        isDark
            ? Color(red: 0x06/255, green: 0x07/255, blue: 0x0A/255)
            : Color(red: 0xF2/255, green: 0xF2/255, blue: 0xF7/255)
    }
    private var cardBg: Color {
        isDark ? Color(red: 0x0E/255, green: 0x13/255, blue: 0x1B/255) : .white
    }
    private var errorCardBg: Color {
        isDark ? Color(red: 0x10/255, green: 0x15/255, blue: 0x1F/255) : .white
    }
    private var pillBg: Color {
        isDark ? Color.white.opacity(0.06) : Color.white.opacity(0.92)
    }
    private var borderStroke: Color {
        isDark ? Color.white.opacity(0.12) : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255).opacity(0.10)
    }
    private var subtleBorder: Color {
        isDark ? Color.white.opacity(0.09) : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255).opacity(0.08)
    }
    private var primaryText: Color {
        isDark ? .white : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255)
    }
    private var secondaryText: Color {
        isDark
            ? Color(red: 0xB8/255, green: 0xC2/255, blue: 0xD0/255)
            : Color(red: 0x47/255, green: 0x55/255, blue: 0x69/255)
    }
    private var mutedText: Color {
        isDark
            ? Color(red: 0x9A/255, green: 0xA4/255, blue: 0xB2/255)
            : Color(red: 0x64/255, green: 0x74/255, blue: 0x8B/255)
    }
    private var activeAccent: Color {
        isDark ? jeffAccentBlue : Color(red: 0x36/255, green: 0x86/255, blue: 0xEE/255)
    }
    private var activeError: Color {
        isDark ? jeffErrorRed : Color(red: 0xDC/255, green: 0x26/255, blue: 0x26/255)
    }
    private var scrimBase: Color {
        isDark ? Color(red: 0x05/255, green: 0x06/255, blue: 0x08/255) : .white
    }

    private var isLoading: Bool {
        !auth.initialized || auth.loading || signingOut || (auth.startupErrorType == .none && !auth.isBanned)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [bgTop, bgMid, bgBase],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if isLoading {
                let cue = JeffRealWorldCue.all[activeCueIdx]

                VStack(spacing: 0) {
                    // Top Brand Pill
                    HStack(spacing: 8) {
                        Image("JeffBrandLogo")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 22, height: 22)
                            .clipShape(Circle())
                        Text("Jeff")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(primaryText)
                        Circle()
                            .fill(activeAccent)
                            .frame(width: 7, height: 7)
                            .scaleEffect(pulse ? 1.18 : 0.85)
                            .opacity(pulse ? 1.0 : 0.45)
                            .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(pillBg, in: Capsule())
                    .overlay(Capsule().stroke(borderStroke, lineWidth: 1))
                    .padding(.top, 14)

                    Spacer()

                    // Center Real-World Capability Showcase Card
                    ZStack {
                        JeffOfflineGifView(assetName: "JeffIntroGif")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        LinearGradient(
                            colors: [
                                scrimBase.opacity(isDark ? 0.42 : 0.24),
                                scrimBase.opacity(isDark ? 0.10 : 0.04),
                                scrimBase.opacity(isDark ? 0.86 : 0.88),
                                scrimBase.opacity(0.98),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        VStack(alignment: .leading, spacing: 0) {
                            Text(JeffL10n.t("What Jeff handles for you", fa: "قابلیت‌های واقعی Jeff"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isDark ? Color(red: 0xD5/255, green: 0xDC/255, blue: 0xE6/255) : Color(red: 0x1E/255, green: 0x29/255, blue: 0x3B/255))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(scrimBase.opacity(isDark ? 0.62 : 0.84), in: Capsule())
                                .overlay(Capsule().stroke(borderStroke, lineWidth: 1))

                            Spacer()

                            VStack(alignment: .leading, spacing: 5) {
                                Text(JeffL10n.t(cue.tagEn, fa: cue.tagFa))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(activeAccent)

                                Text(JeffL10n.t(cue.titleEn, fa: cue.titleFa))
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(primaryText)

                                Text(JeffL10n.t(cue.descEn, fa: cue.descFa))
                                    .font(.system(size: 13))
                                    .foregroundStyle(secondaryText)
                                    .lineSpacing(3)
                            }
                            .id(cue.id)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .bottom)),
                                removal: .opacity.combined(with: .move(edge: .top))
                            ))
                            .animation(.easeInOut(duration: 0.4), value: activeCueIdx)

                            JeffSceneProgressBars(
                                count: JeffRealWorldCue.all.count,
                                activeIndex: activeCueIdx,
                                activeColor: primaryText,
                                inactiveColor: primaryText.opacity(isDark ? 0.22 : 0.18)
                            )
                            .padding(.top, 12)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                    }
                    .frame(height: 320)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .stroke(borderStroke, lineWidth: 1)
                    )

                    Spacer()

                    // Bottom Connecting Status Pill
                    HStack(spacing: 14) {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(isDark ? .white : activeAccent)
                            .scaleEffect(0.95)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(JeffL10n.t("Connecting to Jeff...", fa: "در حال اتصال به Jeff..."))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(primaryText)

                            Text(JeffL10n.t("Verifying your account and syncing models", fa: "در حال بررسی حساب کاربری و همگام‌سازی مدل‌ها"))
                                .font(.system(size: 12))
                                .foregroundStyle(mutedText)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 15)
                    .background(cardBg, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(subtleBorder, lineWidth: 1)
                    )
                    .padding(.bottom, 14)
                }
                .padding(.horizontal, 24)
                .onAppear { pulse = true }
                .onReceive(cueTimer) { _ in
                    withAnimation(.easeInOut(duration: 0.4)) {
                        activeCueIdx = (activeCueIdx + 1) % JeffRealWorldCue.all.count
                    }
                }
            } else {
                errorContent
            }
        }
        .environment(\.layoutDirection, JeffL10n.isPersian ? .rightToLeft : .leftToRight)
    }

    private var effectiveErrorType: JeffNetworkErrorType {
        auth.isBanned ? .banned : auth.startupErrorType
    }

    private var errorIconName: String {
        switch effectiveErrorType {
        case .noInternet: return "wifi.slash"
        case .timeout: return "clock.badge.exclamationmark"
        case .sslError: return "lock.slash"
        case .serverError: return "icloud.slash"
        case .banned: return "hand.raised.slash"
        default: return "exclamationmark.triangle"
        }
    }

    private var errorTitle: String {
        switch effectiveErrorType {
        case .noInternet: return JeffL10n.t("No Internet Connection", fa: "اتصال به اینترنت برقرار نیست")
        case .timeout: return JeffL10n.t("Connection Timed Out", fa: "زمان اتصال به سرور به پایان رسید")
        case .sslError: return JeffL10n.t("Secure Connection Failed", fa: "خطا در برقراری اتصال امن")
        case .serverError: return JeffL10n.t("Server Temporarily Unavailable", fa: "سرور موقتاً در دسترس نیست")
        case .banned: return JeffL10n.t("Account Suspended", fa: "حساب کاربری مسدود شده است")
        default: return JeffL10n.t("Unable to Connect", fa: "خطا در اتصال به حساب کاربری")
        }
    }

    private var errorBody: String {
        switch effectiveErrorType {
        case .noInternet:
            return JeffL10n.t(
                "Please check your Wi-Fi, mobile data, or VPN connection and try again.",
                fa: "لطفاً اتصال Wi-Fi، اینترنت همراه یا VPN خود را بررسی کرده و دوباره تلاش کنید."
            )
        case .timeout:
            return JeffL10n.t(
                "The Jeff server took too long to respond. Your network may be slow or unstable.",
                fa: "پاسخ‌گویی سرور Jeff بیش از حد طول کشید. ممکن است سرعت اینترنت ناپایدار باشد."
            )
        case .sslError:
            return JeffL10n.t(
                "Could not establish a secure connection. Please check your device date and time or VPN settings.",
                fa: "امکان برقراری اتصال امن وجود ندارد. تاریخ و ساعت گوشی یا تنظیمات شبکه/VPN را بررسی کنید."
            )
        case .serverError:
            return JeffL10n.t(
                "Jeff Lab servers are temporarily busy or under maintenance. Please try again in a moment.",
                fa: "سرورهای Jeff Lab موقتاً در حال بروزرسانی یا شلوغ هستند. لطفاً لحظاتی دیگر دوباره تلاش کنید."
            )
        case .banned:
            return JeffL10n.localizeError(auth.banReason)
        default:
            return JeffL10n.t(
                "Something went wrong while signing you in. Please try again.",
                fa: "هنگام ورود به حساب کاربری مشکلی پیش آمد. لطفاً دوباره تلاش کنید."
            )
        }
    }

    private var errorContent: some View {
        VStack {
            HStack(spacing: 10) {
                Image("JeffBrandLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 34, height: 34)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(activeAccent.opacity(0.45), lineWidth: 1))
                Text("Jeff")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(primaryText)
            }
            .padding(.top, 20)

            Spacer()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(activeError.opacity(0.14))
                        .frame(width: 68, height: 68)
                        .overlay(Circle().stroke(activeError.opacity(0.35), lineWidth: 1))
                    Image(systemName: errorIconName)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(activeError)
                }

                Text(errorTitle)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(primaryText)
                    .multilineTextAlignment(.center)

                Text(errorBody)
                    .font(.subheadline)
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 30)
            .frame(maxWidth: .infinity)
            .background(errorCardBg, in: RoundedRectangle(cornerRadius: 22))
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(isDark ? Color(red: 0x1F/255, green: 0x29/255, blue: 0x3B/255) : borderStroke, lineWidth: 1)
            )

            Spacer()

            VStack(spacing: 12) {
                if effectiveErrorType != .banned {
                    Button {
                        Task { await auth.syncAndProvision() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.clockwise")
                            Text(JeffL10n.t("Try Again", fa: "تلاش مجدد"))
                                .fontWeight(.bold)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(activeAccent, in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(isDark ? Color(red: 0x0B/255, green: 0x13/255, blue: 0x20/255) : .white)
                    }
                }

                Button {
                    Task {
                        signingOut = true
                        await auth.logout()
                        signingOut = false
                    }
                } label: {
                    Text(JeffL10n.t("Sign Out", fa: "خروج از حساب"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(mutedText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 28)
    }
}

// MARK: - 2. Intro Welcome Screen

private struct JeffIntroWelcomeView: View {
    let onGetStarted: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var activeCueIdx = 0
    private let cueTimer = Timer.publish(every: 2.35, on: .main, in: .common).autoconnect()

    private var isDark: Bool { colorScheme == .dark }
    private var bgBase: Color {
        isDark
            ? Color(red: 0x05/255, green: 0x06/255, blue: 0x08/255)
            : Color(red: 0xF2/255, green: 0xF2/255, blue: 0xF7/255)
    }
    private var primaryText: Color {
        isDark ? .white : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255)
    }
    private var secondaryText: Color {
        isDark
            ? Color(red: 0xB4/255, green: 0xBE/255, blue: 0xCC/255)
            : Color(red: 0x47/255, green: 0x55/255, blue: 0x69/255)
    }
    private var footerText: Color {
        isDark
            ? Color(red: 0x77/255, green: 0x82/255, blue: 0x94/255)
            : Color(red: 0x64/255, green: 0x74/255, blue: 0x8B/255)
    }
    private var activeAccent: Color {
        isDark ? jeffAccentBlue : Color(red: 0x36/255, green: 0x86/255, blue: 0xEE/255)
    }
    private var topPillBg: Color {
        isDark ? bgBase.opacity(0.66) : Color.white.opacity(0.84)
    }
    private var topBadgeBg: Color {
        isDark ? bgBase.opacity(0.55) : Color.white.opacity(0.80)
    }
    private var topPillStroke: Color {
        isDark ? Color.white.opacity(0.14) : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255).opacity(0.10)
    }

    var body: some View {
        let cue = JeffRealWorldCue.all[activeCueIdx]

        ZStack(alignment: .top) {
            bgBase
                .ignoresSafeArea()

            // Full-bleed real-world GIF melting smoothly into current theme background
            GeometryReader { geo in
                ZStack {
                    JeffOfflineGifView(assetName: "JeffIntroGif")
                        .frame(width: geo.size.width, height: geo.size.height * 0.62)

                    LinearGradient(
                        colors: [
                            bgBase.opacity(isDark ? 0.62 : 0.36),
                            bgBase.opacity(isDark ? 0.08 : 0.04),
                            bgBase.opacity(isDark ? 0.76 : 0.78),
                            bgBase,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(width: geo.size.width, height: geo.size.height * 0.62)
                }
            }
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                // Top minimal brand header
                HStack {
                    HStack(spacing: 8) {
                        Image("JeffBrandLogo")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 22, height: 22)
                            .clipShape(Circle())
                        Text("Jeff")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(primaryText)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .background(topPillBg, in: Capsule())
                    .overlay(Capsule().stroke(topPillStroke, lineWidth: 1))

                    Spacer()

                    Text(JeffL10n.t("Real-World AI", fa: "هوش مصنوعی اجرایی"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isDark ? Color(red: 0xD0/255, green: 0xD8/255, blue: 0xE4/255) : Color(red: 0x33/255, green: 0x41/255, blue: 0x55/255))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(topBadgeBg, in: Capsule())
                        .overlay(Capsule().stroke(topPillStroke, lineWidth: 1))
                }
                .padding(.top, 12)

                Spacer()

                // Bottom kinetic editorial block
                VStack(alignment: .leading, spacing: 12) {
                    Text(JeffL10n.t(cue.tagEn, fa: cue.tagFa))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(activeAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(activeAccent.opacity(isDark ? 0.14 : 0.12), in: Capsule())
                        .overlay(Capsule().stroke(activeAccent.opacity(isDark ? 0.30 : 0.25), lineWidth: 1))

                    Text(JeffL10n.t(cue.titleEn, fa: cue.titleFa))
                        .font(.system(size: 31, weight: .heavy))
                        .foregroundStyle(primaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(JeffL10n.t(cue.descEn, fa: cue.descFa))
                        .font(.system(size: 15))
                        .foregroundStyle(secondaryText)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .id(cue.id)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .bottom)),
                    removal: .opacity.combined(with: .move(edge: .top))
                ))
                .animation(.easeInOut(duration: 0.42), value: activeCueIdx)

                JeffSceneProgressBars(
                    count: JeffRealWorldCue.all.count,
                    activeIndex: activeCueIdx,
                    activeColor: primaryText,
                    inactiveColor: primaryText.opacity(isDark ? 0.22 : 0.18)
                )
                .padding(.top, 20)

                Button(action: onGetStarted) {
                    Text(JeffL10n.t("Get Started", fa: "بزن بریم"))
                        .font(.system(size: 16, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(isDark ? Color.white : Color(red: 0x0F/255, green: 0x17/255, blue: 0x2A/255), in: Capsule())
                        .foregroundStyle(isDark ? Color(red: 0x05/255, green: 0x06/255, blue: 0x08/255) : Color.white)
                }
                .padding(.top, 26)

                Text(JeffL10n.t("Powered by Jeff Lab Real-World Models", fa: "قدرت‌گرفته از زیرساخت اختصاصی Jeff Lab"))
                    .font(.system(size: 11))
                    .foregroundStyle(footerText)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
            }
            .padding(.horizontal, 26)
        }
        .onReceive(cueTimer) { _ in
            withAnimation(.easeInOut(duration: 0.42)) {
                activeCueIdx = (activeCueIdx + 1) % JeffRealWorldCue.all.count
            }
        }
        .environment(\.layoutDirection, JeffL10n.isPersian ? .rightToLeft : .leftToRight)
    }
}

// MARK: - 3. Native Auth Screen (Login / Register + Birth Date + Referral + OTP / Forgot Password)

private enum JeffAuthTab: Int {
    case login = 0
    case register = 1
    case forgot = 2
}

private struct JeffPasswordStrengthCardView: View {
    let password: String

    private var eval: JeffL10n.PasswordStrengthEval {
        JeffL10n.evaluatePassword(password)
    }

    private var activeColor: Color {
        if password.isEmpty { return Color.secondary.opacity(0.4) }
        if eval.hasInvalidChars || eval.score <= 1 {
            return Color(red: 0xEF/255, green: 0x53/255, blue: 0x50/255)
        }
        if eval.score == 2 {
            return Color(red: 0xE6/255, green: 0xB8/255, blue: 0x5C/255)
        }
        return Color(red: 0x4C/255, green: 0xAF/255, blue: 0x50/255)
    }

    private var strengthLabel: String {
        if password.isEmpty { return JeffL10n.t("Required", fa: "الزامی") }
        if eval.hasSpace { return JeffL10n.t("No spaces allowed", fa: "فاصله مجاز نیست") }
        if eval.hasNonAscii { return JeffL10n.t("English & symbols only", fa: "فقط انگلیسی و علائم مجاز است") }
        switch eval.score {
        case 0, 1: return JeffL10n.t("Weak", fa: "ضعیف")
        case 2: return JeffL10n.t("Standard", fa: "استاندارد")
        default: return JeffL10n.t("Strong", fa: "قوی")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(JeffL10n.t("Password strength:", fa: "قدرت رمز عبور:"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(strengthLabel)
                    .font(.caption.bold())
                    .foregroundStyle(password.isEmpty ? Color.secondary : activeColor)
                    .multilineTextAlignment(.trailing)
            }

            HStack(spacing: 6) {
                ForEach(1...3, id: \.self) { seg in
                    let lit = eval.hasInvalidChars ? (seg == 1) : (eval.score >= seg)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(lit ? activeColor : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                reqRow(
                    met: !password.isEmpty && eval.isAsciiStandard,
                    failed: eval.hasInvalidChars,
                    title: JeffL10n.t("English letters, numbers & symbols only (no spaces/Persian)", fa: "فقط حروف و اعداد انگلیسی و علائم خاص (بدون فارسی و فاصله)")
                )
                reqRow(
                    met: eval.hasMinLen,
                    failed: false,
                    title: JeffL10n.t("At least 8 characters", fa: "حداقل ۸ کاراکتر")
                )
                reqRow(
                    met: eval.hasLatinLetter,
                    failed: false,
                    title: JeffL10n.t("Contains English letters (A-Z)", fa: "شامل حروف انگلیسی (A-Z)")
                )
                reqRow(
                    met: eval.hasAsciiDigit,
                    failed: false,
                    title: JeffL10n.t("Contains English numbers (0-9)", fa: "شامل عدد انگلیسی (0-9)")
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(UIColor.secondarySystemBackground).opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12).stroke(
                eval.hasInvalidChars ? Color.red.opacity(0.65) : Color.secondary.opacity(0.2),
                lineWidth: 1
            )
        )
    }

    private func reqRow(met: Bool, failed: Bool, title: String) -> some View {
        let okGreen = Color(red: 0x4C/255, green: 0xAF/255, blue: 0x50/255)
        let errRed = Color(red: 0xEF/255, green: 0x53/255, blue: 0x50/255)
        let iconName = failed ? "xmark.circle.fill" : (met ? "checkmark.circle.fill" : "circle")
        let iconColor = failed ? errRed : (met ? okGreen : Color.secondary.opacity(0.65))
        let textColor = failed ? errRed : (met ? okGreen : Color.secondary)
        return HStack(spacing: 6) {
            Image(systemName: iconName)
                .font(.system(size: 13))
                .foregroundStyle(iconColor)
            Text(title)
                .font(.caption)
                .foregroundStyle(textColor)
        }
    }
}

struct JeffNativeAuthView: View {
    @ObservedObject private var auth = JeffLabAuthManager.shared

    @State private var showIntro = true
    @State private var tab: JeffAuthTab = .login
    @State private var fullName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var birthDate = ""
    @State private var referralCode = ""
    @State private var termsAccepted = false
    @State private var otpCode = ""
    @State private var otpSent = false
    @State private var showPassword = false
    @State private var showConfirmPassword = false
    @State private var showDatePicker = false
    @State private var pickedDate = Calendar.current.date(byAdding: .year, value: -22, to: Date()) ?? Date()
    @State private var busy = false
    @State private var errorMsg: String? = nil
    @State private var infoMsg: String? = nil

    var body: some View {
        if showIntro {
            JeffIntroWelcomeView {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showIntro = false
                }
            }
        } else {
            authFormBody
        }
    }

    private var authFormBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                Spacer(minLength: 24)

                Image("JeffBrandLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 76, height: 76)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.secondary.opacity(0.35), lineWidth: 1))

                VStack(spacing: 6) {
                    Text("Jeff")
                        .font(.title.bold())
                    Text(JeffL10n.t(
                        "Sign in with your Jeff Lab account",
                        fa: "با حساب کاربری Jeff Lab خود وارد شوید"
                    ))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                }

                if tab == .register && otpSent {
                    VStack(spacing: 8) {
                        Image(systemName: "envelope.badge.shield.half.filled")
                            .font(.system(size: 30))
                            .foregroundStyle(jeffAccentBlue)
                        Text(JeffL10n.t("Verify Your Email", fa: "تایید ایمیل"))
                            .font(.headline)
                        Text(JeffL10n.t(
                            "Enter the 6-digit verification code sent to \(email.trimmingCharacters(in: .whitespacesAndNewlines))",
                            fa: "کد تایید ۶ رقمی ارسال‌شده به \(email.trimmingCharacters(in: .whitespacesAndNewlines)) را وارد کنید"
                        ))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                    .padding(.vertical, 6)
                } else if tab != .forgot {
                    Picker("", selection: Binding(
                        get: { tab == .login ? 0 : 1 },
                        set: { val in
                            tab = (val == 0) ? .login : .register
                            otpSent = false
                            confirmPassword = ""
                            errorMsg = nil
                            infoMsg = nil
                        }
                    )) {
                        Text(JeffL10n.t("Sign In", fa: "ورود")).tag(0)
                        Text(JeffL10n.t("Create Account", fa: "ثبت‌نام")).tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 6)
                } else {
                    Text(JeffL10n.t("Reset Password", fa: "بازیابی رمز عبور"))
                        .font(.headline)
                        .padding(.vertical, 6)
                }

                VStack(spacing: 12) {
                    if tab == .register && !otpSent {
                        styledField(
                            placeholder: JeffL10n.t("Full Name", fa: "نام و نام خانوادگی"),
                            text: $fullName,
                            disabled: busy || otpSent
                        )
                    }

                    if !(tab == .register && otpSent) {
                        styledField(
                            placeholder: JeffL10n.t("Email", fa: "ایمیل"),
                            text: $email,
                            keyboard: .emailAddress,
                            disabled: busy || (otpSent && tab != .login)
                        )
                    }

                    if tab == .login || (tab == .register && !otpSent) || (tab == .forgot && otpSent) {
                        HStack {
                            Group {
                                if showPassword {
                                    TextField(
                                        tab == .forgot
                                            ? JeffL10n.t("New Password", fa: "رمز عبور جدید")
                                            : JeffL10n.t("Password", fa: "رمز عبور"),
                                        text: $password
                                    )
                                } else {
                                    SecureField(
                                        tab == .forgot
                                            ? JeffL10n.t("New Password", fa: "رمز عبور جدید")
                                            : JeffL10n.t("Password", fa: "رمز عبور"),
                                        text: $password
                                    )
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(busy || (tab == .register && otpSent))

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

                        if tab == .login && !password.isEmpty && JeffL10n.hasInvalidPasswordChars(password) {
                            HStack(spacing: 6) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.red)
                                Text(JeffL10n.t(
                                    "Please switch your keyboard to English (no spaces or Persian characters).",
                                    fa: "لطفاً کیبورد خود را به انگلیسی تغییر دهید (حروف فارسی و فاصله مجاز نیست)."
                                ))
                                .font(.caption)
                                .foregroundStyle(.red)
                                Spacer()
                            }
                            .padding(.horizontal, 4)
                        }

                        if (tab == .register && !otpSent) || (tab == .forgot && otpSent) {
                            JeffPasswordStrengthCardView(password: password)

                            HStack {
                                Group {
                                    if showConfirmPassword {
                                        TextField(
                                            JeffL10n.t("Confirm Password", fa: "تکرار رمز عبور"),
                                            text: $confirmPassword
                                        )
                                    } else {
                                        SecureField(
                                            JeffL10n.t("Confirm Password", fa: "تکرار رمز عبور"),
                                            text: $confirmPassword
                                        )
                                    }
                                }
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .disabled(busy)

                                Button {
                                    showConfirmPassword.toggle()
                                } label: {
                                    Image(systemName: showConfirmPassword ? "eye.slash" : "eye")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 50)
                            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12).stroke(
                                    (!confirmPassword.isEmpty && confirmPassword != password)
                                        ? Color.red.opacity(0.75)
                                        : Color.secondary.opacity(0.25),
                                    lineWidth: 1
                                )
                            )

                            if !confirmPassword.isEmpty {
                                let matched = (confirmPassword == password)
                                HStack(spacing: 6) {
                                    Image(systemName: matched ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(matched ? Color.green : Color.red)
                                    Text(
                                        matched
                                            ? JeffL10n.t("Passwords match", fa: "رمز عبور مطابقت دارد")
                                            : JeffL10n.t("Passwords do not match.", fa: "رمز عبور و تکرار آن یکسان نیستند.")
                                    )
                                    .font(.caption)
                                    .foregroundStyle(matched ? Color.green : Color.red)
                                    Spacer()
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                    }

                    if tab == .register && !otpSent {
                        HStack {
                            TextField(
                                JeffL10n.t("Birth Date (e.g. 1999-05-15 or 1378/02/24)", fa: "تاریخ تولد (مثلاً 1378/05/12)"),
                                text: $birthDate
                            )
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .disabled(busy)

                            Button {
                                showDatePicker = true
                            } label: {
                                Image(systemName: "calendar")
                                    .foregroundStyle(jeffAccentBlue)
                            }
                            .disabled(busy)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

                    HStack(alignment: .top, spacing: 10) {
                        Button {
                            termsAccepted.toggle()
                            errorMsg = nil
                        } label: {
                            Image(systemName: termsAccepted ? "checkmark.square.fill" : "square")
                                .font(.system(size: 20))
                                .foregroundStyle(termsAccepted ? jeffAccentBlue : Color.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(JeffL10n.t(
                                "I have read and accept the Terms & Privacy Policy.",
                                fa: "قوانین و سیاست حریم خصوصی Jeff Lab را مطالعه کرده و می‌پذیرم."
                            ))
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .onTapGesture {
                                if !busy {
                                    termsAccepted.toggle()
                                    errorMsg = nil
                                }
                            }

                            if let privacyURL = URL(string: "https://jefflab.ir/privacy") {
                                Link(destination: privacyURL) {
                                    Text(JeffL10n.t(
                                        "Read Terms & Privacy Policy ↗",
                                        fa: "مطالعه قوانین و حریم خصوصی (jefflab.ir/privacy) ↗"
                                    ))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(jeffAccentBlue)
                                    .underline()
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                termsAccepted ? jeffAccentBlue.opacity(0.45) : Color.secondary.opacity(0.25),
                                lineWidth: 1
                            )
                    )


                    }

                    if otpSent && tab != .login {
                        styledField(
                            placeholder: JeffL10n.t("6-Digit Verification Code", fa: "کد تایید ۶ رقمی"),
                            text: $otpCode,
                            keyboard: .numberPad,
                            disabled: busy
                        )
                    }
                }

                if let errorMsg, !errorMsg.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundStyle(.red)
                        Text(errorMsg)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.35), lineWidth: 1))
                }

                if let infoMsg, !infoMsg.isEmpty {
                    Text(infoMsg)
                        .font(.footnote)
                        .foregroundStyle(jeffAccentBlue)
                        .multilineTextAlignment(.center)
                }

                Button {
                    submitAction()
                } label: {
                    Group {
                        if busy {
                            ProgressView()
                                .tint(Color(red: 0x0B/255, green: 0x13/255, blue: 0x20/255))
                        } else {
                            Text(actionTitle)
                                .fontWeight(.bold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(jeffAccentBlue, in: RoundedRectangle(cornerRadius: 13))
                    .foregroundStyle(Color(red: 0x0B/255, green: 0x13/255, blue: 0x20/255))
                }
                .disabled(busy)
                .padding(.top, 6)

                if otpSent && tab != .login {
                    Button {
                        otpSent = false
                        otpCode = ""
                        errorMsg = nil
                        infoMsg = nil
                    } label: {
                        Text(JeffL10n.t("Change Email", fa: "تغییر ایمیل"))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
                    }
                    .disabled(busy)
                }

                if tab == .login {
                    Button {
                        tab = .forgot
                        otpSent = false
                        otpCode = ""
                        password = ""
                        confirmPassword = ""
                        errorMsg = nil
                        infoMsg = nil
                    } label: {
                        Text(JeffL10n.t("Forgot Password?", fa: "رمز عبور را فراموش کرده‌اید؟"))
                            .font(.subheadline)
                            .foregroundStyle(jeffAccentBlue)
                    }
                    .disabled(busy)
                    .padding(.top, 4)

                    VStack(spacing: 4) {
                        Text(JeffL10n.t(
                            "By signing in, you agree to the Jeff Lab Terms & Privacy Policy.",
                            fa: "با ورود به حساب، قوانین و حریم خصوصی Jeff Lab را می‌پذیرید."
                        ))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                        if let privacyURL = URL(string: "https://jefflab.ir/privacy") {
                            Link(destination: privacyURL) {
                                Text(JeffL10n.t(
                                    "Read Terms & Privacy Policy ↗",
                                    fa: "مطالعه قوانین و حریم خصوصی (jefflab.ir/privacy) ↗"
                                ))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(jeffAccentBlue)
                                .underline()
                            }
                        }
                    }
                    .padding(.top, 8)
                } else if tab == .forgot {
                    Button {
                        tab = .login
                        otpSent = false
                        otpCode = ""
                        errorMsg = nil
                        infoMsg = nil
                    } label: {
                        Text(JeffL10n.t("Back to Sign In", fa: "بازگشت به ورود"))
                            .font(.subheadline)
                            .foregroundStyle(jeffAccentBlue)
                    }
                    .disabled(busy)
                    .padding(.top, 4)
                }

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 24)
        }
        .background(Color(UIColor.systemBackground).ignoresSafeArea())
        .environment(\.layoutDirection, JeffL10n.isPersian ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                VStack {
                    DatePicker(
                        JeffL10n.t("Birth Date", fa: "تاریخ تولد"),
                        selection: $pickedDate,
                        in: ...Date(),
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .padding()
                    Spacer()
                }
                .navigationTitle(JeffL10n.t("Pick Birth Date", fa: "انتخاب تاریخ تولد"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(JeffL10n.t("Cancel", fa: "انصراف")) { showDatePicker = false }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(JeffL10n.t("Done", fa: "تایید")) {
                            let fmt = DateFormatter()
                            fmt.locale = Locale(identifier: "en_US_POSIX")
                            fmt.dateFormat = "yyyy-MM-dd"
                            birthDate = fmt.string(from: pickedDate)
                            errorMsg = nil
                            showDatePicker = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func styledField(
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        disabled: Bool = false
    ) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboard)
            .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
            .autocorrectionDisabled(keyboard == .emailAddress || keyboard == .numberPad)
            .disabled(disabled)
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
    }

    private var actionTitle: String {
        switch tab {
        case .login:
            return JeffL10n.t("Sign In", fa: "ورود به Jeff")
        case .register:
            return otpSent
                ? JeffL10n.t("Verify & Create Account", fa: "تایید کد و ساخت حساب")
                : JeffL10n.t("Register", fa: "ثبت‌نام")
        case .forgot:
            return otpSent
                ? JeffL10n.t("Reset Password", fa: "ثبت رمز عبور جدید")
                : JeffL10n.t("Send Recovery Code", fa: "ارسال کد بازیابی")
        }
    }

    private func submitAction() {
        errorMsg = nil
        infoMsg = nil
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
            errorMsg = JeffL10n.t("Please enter a valid email address.", fa: "لطفاً یک ایمیل معتبر وارد کنید.")
            return
        }
        if tab == .register && fullName.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
            errorMsg = JeffL10n.t("Please enter your full name.", fa: "لطفاً نام خود را وارد کنید.")
            return
        }
        if tab == .login {
            if password.isEmpty {
                errorMsg = JeffL10n.t("Please enter your password.", fa: "لطفاً رمز عبور خود را وارد کنید.")
                return
            }
            if JeffL10n.hasInvalidPasswordChars(password) {
                errorMsg = JeffL10n.t(
                    "Password must use English letters, numbers, and standard symbols only (switch keyboard to English).",
                    fa: "رمز عبور فقط باید شامل حروف انگلیسی، اعداد و علائم خاص باشد (لطفاً کیبورد خود را به انگلیسی تغییر دهید)."
                )
                return
            }
        }
        if (tab == .register && !otpSent) || (tab == .forgot && otpSent) {
            if let pwErr = JeffL10n.validatePasswordError(password) {
                errorMsg = pwErr
                return
            }
            if password != confirmPassword {
                errorMsg = JeffL10n.t(
                    "Passwords do not match.",
                    fa: "رمز عبور و تکرار آن یکسان نیستند."
                )
                return
            }
        }
        if tab == .register && !otpSent && !JeffL10n.isValidBirthDate(birthDate) {
            errorMsg = JeffL10n.t("Please enter a valid birth date.", fa: "لطفاً تاریخ تولد معتبر وارد کنید.")
            return
        }
        if tab == .register && !otpSent && !termsAccepted {
            errorMsg = JeffL10n.t(
                "Please read and accept the Terms & Privacy Policy to create an account.",
                fa: "برای ساخت حساب کاربری، مطالعه و پذیرش قوانین و حریم خصوصی الزامی است."
            )
            return
        }
        let cleanBirthDate = JeffL10n.normalizeDigits(birthDate)
        let cleanOtp = JeffL10n.normalizeDigits(otpCode).filter { $0.isASCII && $0.isNumber }
        if otpSent && tab != .login {
            if cleanOtp.isEmpty {
                errorMsg = JeffL10n.t("Please enter the verification code.", fa: "لطفاً کد تایید را وارد کنید.")
                return
            }
            if cleanOtp.count != 6 {
                errorMsg = JeffL10n.t("Verification code must be 6 digits.", fa: "کد تایید باید دقیقاً ۶ رقم باشد.")
                return
            }
        }

        Task {
            busy = true
            defer { busy = false }
            switch tab {
            case .login:
                let res = await auth.login(email: cleanEmail, password: password)
                if case .failure(let err) = res {
                    errorMsg = JeffL10n.localizeError(err.message)
                }
            case .register where !otpSent:
                let res = await auth.sendSignupOtp(
                    name: fullName,
                    email: cleanEmail,
                    password: password,
                    birthDateIso: cleanBirthDate,
                    referralCode: referralCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                )
                switch res {
                case .success(let msg):
                    otpSent = true
                    infoMsg = JeffL10n.isPersian ? msg : "Verification code sent to your email."
                case .failure(let err):
                    errorMsg = JeffL10n.localizeError(err.message)
                }
            case .register:
                let res = await auth.verifySignupOtp(email: cleanEmail, otpCode: cleanOtp)
                if case .failure(let err) = res {
                    errorMsg = JeffL10n.localizeError(err.message)
                }
            case .forgot where !otpSent:
                let res = await auth.sendForgotPasswordOtp(email: cleanEmail)
                switch res {
                case .success(let msg):
                    otpSent = true
                    infoMsg = JeffL10n.isPersian ? msg : "Recovery code sent to your email."
                case .failure(let err):
                    errorMsg = JeffL10n.localizeError(err.message)
                }
            case .forgot:
                let res = await auth.resetPassword(email: cleanEmail, otpCode: cleanOtp, newPassword: password)
                switch res {
                case .success:
                    otpSent = false
                    otpCode = ""
                    password = ""
                    confirmPassword = ""
                    tab = .login
                    infoMsg = JeffL10n.t("Password updated. You can now sign in.", fa: "رمز عبور با موفقیت تغییر کرد. اکنون وارد شوید.")
                case .failure(let err):
                    errorMsg = JeffL10n.localizeError(err.message)
                }
            }
        }
    }
}

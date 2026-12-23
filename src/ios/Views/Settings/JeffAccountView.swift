import SwiftUI
import UIKit

struct JeffHomeCenterChargePillView: View {
    let onTap: () -> Void
    @ObservedObject private var auth = JeffLabAuthManager.shared

    private var planLabel: String {
        if let s = auth.subscription, s.enrolled {
            let nm = JeffI18n.isPersian ? (s.titleFa.isEmpty ? s.planKey : s.titleFa) : (s.titleEn.isEmpty ? s.planKey.capitalized : s.titleEn)
            if s.isFree || s.planKey == "free" {
                return JeffI18n.t("upgrade")
            }
            return nm
        }
        return JeffI18n.t("upgrade")
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.22, green: 0.74, blue: 0.97))
                Text(planLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .foregroundStyle(Color(UIColor.label))
            }
            .padding(.horizontal, 18)
            .frame(height: 46)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule().stroke(
                    LinearGradient(
                        colors: [Color(red: 0.22, green: 0.74, blue: 0.97).opacity(0.45), Color.primary.opacity(0.14)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

struct JeffModelPopupOverlay: View {
    @Binding var isPresented: Bool
    let currentModelId: String
    let entries: [ModelEntry]
    let onPick: (ModelEntry) -> Void

    @ObservedObject private var auth = JeffLabAuthManager.shared
    @State private var lockNotice: String? = nil

    var body: some View {
        let isFa = JeffL10n.isPersian
        let sorted = entries.sorted { JeffModelMeta.rank(for: $0.model.id) < JeffModelMeta.rank(for: $1.model.id) }
        ZStack(alignment: .top) {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                        isPresented = false
                    }
                }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(JeffI18n.t("choose_model"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            isPresented = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .background(Color.primary.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 2)

                if let lockNotice {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(lockNotice)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(ChatColors.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal, 10)
                }

                ForEach(sorted) { entry in
                    let mid = entry.model.id
                    let locked = !auth.isPackAllowed(mid)
                    let active = !locked && currentModelId.lowercased() == mid.lowercased()
                    let reqPlan = locked ? auth.requiredPlanName(for: mid, isFa: isFa) : nil
                    let badge = JeffModelMeta.badge(for: mid)
                    let sub = JeffModelMeta.subtitle(for: mid)
                    Button {
                        if locked {
                            if let reqPlan {
                                lockNotice = isFa
                                    ? "برای استفاده از این مدل، حساب خود را به پلن \(reqPlan) ارتقا دهید."
                                    : "Upgrade to the \(reqPlan) plan to unlock this model."
                            } else {
                                lockNotice = isFa
                                    ? "این مدل در پلن فعلی شما فعال نیست. برای دسترسی، پلن خود را ارتقا دهید."
                                    : "This model is not included in your current plan. Upgrade to unlock."
                            }
                            return
                        }
                        onPick(entry)
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            isPresented = false
                        }
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: locked ? "lock.fill" : JeffModelMeta.symbol(for: mid))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(locked ? Color.secondary : ChatColors.primaryText)
                                .frame(width: 34, height: 34)
                                .background(Color.primary.opacity(locked ? 0.05 : 0.09), in: RoundedRectangle(cornerRadius: 10))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(JeffModelMeta.displayName(for: mid, fallback: entry.model.displayName))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(locked ? .secondary : ChatColors.primaryText)
                                    if locked {
                                        Text(JeffL10n.t("Locked", fa: "قفل"))
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.primary.opacity(0.08), in: Capsule())
                                    } else if !badge.isEmpty {
                                        Text(badge)
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.primary.opacity(0.08), in: Capsule())
                                    }
                                }
                                if locked {
                                    Text(reqPlan.map {
                                        isFa ? "با ارتقا به پلن \($0) قابل استفاده است" : "Requires \($0) plan"
                                    } ?? (isFa ? "با ارتقای پلن قابل استفاده است" : "Requires plan upgrade"))
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(ChatColors.primaryText.opacity(0.75))
                                        .lineLimit(1)
                                }
                                if !sub.isEmpty {
                                    Text(sub)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 4)
                            if active {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(ChatColors.primaryText)
                            } else if locked {
                                Image(systemName: "lock")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(
                            active ? Color.primary.opacity(0.08) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                        .opacity(locked ? 0.72 : 1.0)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .task {
                await auth.fetchSubscriptionStatus()
                _ = await auth.fetchPlansCatalog(lang: JeffI18n.langCode)
            }
            .padding(8)
            .frame(maxWidth: 340)
            .background(Color(UIColor.secondarySystemGroupedBackground).opacity(0.97), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.primary.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.32), radius: 24, x: 0, y: 12)
            .padding(.horizontal, 16)
            .padding(.top, 56)
            .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
            .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .top)))
        }
    }
}



struct JeffAccountView: View {
    @ObservedObject private var auth = JeffLabAuthManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showLogoutConfirm = false
    @State private var refreshing = false

    private var currentPlanName: String {
        if let s = auth.subscription, s.enrolled {
            let n = JeffI18n.isPersian ? (s.titleFa.isEmpty ? s.planKey : s.titleFa) : (s.titleEn.isEmpty ? s.planKey.capitalized : s.titleEn)
            return n.isEmpty ? "Free" : n
        }
        return JeffI18n.pick(en: "Free", fa: "رایگان", ar: "مجاني", tr: "Ücretsiz", ru: "Бесплатно", de: "Gratis", fr: "Gratuit", es: "Gratis", zh: "免费版", ja: "無料", ko: "무료")
    }

    private var isPaidPlan: Bool {
        if let s = auth.subscription, s.enrolled {
            return !s.isFree && s.planKey != "free"
        }
        return false
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Image("JeffBrandLogo")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 50, height: 50)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.35), lineWidth: 1.2))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(auth.user?.name.isEmpty == false ? auth.user!.name : "Jeff User")
                                .font(.headline)
                            Text(auth.user?.email ?? "")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            Task {
                                refreshing = true
                                await auth.syncAndProvision()
                                _ = await auth.fetchSubscriptionStatus()
                                refreshing = false
                            }
                        } label: {
                            if refreshing || auth.loading {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                        .buttonStyle(.borderless)
                    }

                    Divider()

                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(JeffI18n.t("current_plan"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 6) {
                                Text(currentPlanName)
                                    .font(.title3.bold())
                                Text(JeffI18n.t("active"))
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(isPaidPlan ? Color.cyan : Color.green)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background((isPaidPlan ? Color.cyan : Color.green).opacity(0.14), in: Capsule())
                            }
                        }
                        Spacer()
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text(JeffI18n.pick(en: "Jeff Lab Account", fa: "حساب کاربری Jeff Lab", ar: "حساب Jeff Lab", tr: "Jeff Lab Hesabı", ru: "Аккаунт Jeff Lab"))
            }

            Section {
                NavigationLink {
                    JeffChargeAccountView()
                } label: {
                    Label {
                        Text(JeffI18n.t("subscription"))
                            .font(.body.weight(.semibold))
                    } icon: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(.cyan)
                    }
                }

                if let privacyURL = URL(string: "https://jefflab.ir/privacy") {
                    Link(destination: privacyURL) {
                        HStack {
                            Label(
                                JeffI18n.pick(en: "Terms & Privacy Policy", fa: "قوانین و حریم خصوصی", ar: "الشروط والخصوصية", tr: "Koşullar ve Gizlilik", ru: "Условия и конфиденциальность"),
                                systemImage: "doc.text.fill"
                            )
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    showLogoutConfirm = true
                } label: {
                    HStack {
                        Spacer()
                        Label(
                            JeffI18n.pick(en: "Sign Out", fa: "خروج از حساب", ar: "تسجيل الخروج", tr: "Çıkış Yap", ru: "Выйти"),
                            systemImage: "rectangle.portrait.and.arrow.right"
                        )
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(JeffI18n.pick(en: "Jeff Account", fa: "حساب کاربری Jeff"))
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
        .task {
            if auth.pendingPaymentOrderId != nil {
                await auth.verifyPendingPaymentAndSync()
            } else {
                await auth.syncAndProvision()
            }
            _ = await auth.fetchSubscriptionStatus()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task {
                    if auth.pendingPaymentOrderId != nil {
                        await auth.verifyPendingPaymentAndSync()
                    } else {
                        await auth.syncAndProvision()
                    }
                    _ = await auth.fetchSubscriptionStatus()
                }
            }
        }
        .alert(
            JeffI18n.pick(en: "Sign Out of Jeff?", fa: "خروج از حساب Jeff؟"),
            isPresented: $showLogoutConfirm
        ) {
            Button(JeffI18n.pick(en: "Cancel", fa: "انصراف"), role: .cancel) {}
            Button(JeffI18n.pick(en: "Sign Out", fa: "خروج"), role: .destructive) {
                Task { await auth.logout() }
            }
        } message: {
            Text(JeffI18n.pick(
                en: "Your local Jeff session will be removed from this device.",
                fa: "اطلاعات نشست Jeff از این دستگاه حذف خواهد شد."
            ))
        }
    }
}


// MARK: - In-App Charge & Usage Analytics Screen (1D..3Y Chart + Live Server Pricing)

enum JeffChargeTab: Int {
    case plans = 0
    case usage = 1
    case history = 2
}

struct JeffChargeAccountView: View {
    var showCloseButton: Bool = false
    var initialTab: JeffChargeTab = .plans

    @ObservedObject private var auth = JeffLabAuthManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss

    @State private var tab: JeffChargeTab = .plans
    @State private var plansCatalog: [JeffSubPlan] = []
    @State private var plansLoading = true
    @State private var plansError: String? = nil


    @State private var payingTag: String? = nil
    @State private var actionError: String? = nil

    @State private var usageRange: String = "30d"
    @State private var usageData: JeffUsageChartData? = nil
    @State private var usageLoading = false
    @State private var usageError: String? = nil
    @State private var selectedBarIdx: Int? = nil

    @State private var invoices: [JeffPaymentInvoiceItem] = []
    @State private var historyLoading = false
    @State private var reverifyingId: String? = nil

    private var isFa: Bool { JeffL10n.isPersian }
    private var apiLang: String { isFa ? "fa" : "en" }

    private func fmtNum(_ v: Int64) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.locale = Locale(identifier: isFa ? "fa_IR" : "en_US")
        return nf.string(from: NSNumber(value: v)) ?? "\(v)"
    }

    private func fmtToman(_ v: Int64) -> String {
        let n = fmtNum(v)
        return isFa ? "\(n) تومان" : "\(n) Toman"
    }

    private func fmtCompactTokens(_ tokens: Int64) -> String {
        if tokens >= 1_000_000 { return String(format: "%.1fM", Double(tokens) / 1_000_000.0) }
        if tokens >= 1_000 { return String(format: "%.1fK", Double(tokens) / 1_000.0) }
        return "\(tokens)"
    }

    private func asciiDigits(_ raw: String) -> String {
        JeffL10n.normalizeDigits(raw).filter { $0.isASCII && $0.isNumber }
    }

    private func planTitle(_ key: String) -> String {
        switch key {
        case "starter": return JeffL10n.t("Starter Package", fa: "بسته شارژ پایه (Starter)")
        case "pro": return JeffL10n.t("Pro VIP Package", fa: "بسته شارژ حرفه‌ای VIP")
        case "super": return JeffL10n.t("Super VIP Package", fa: "بسته شارژ سوپر VIP")
        default: return JeffL10n.t("Ultra VIP Package", fa: "بسته شارژ اولترا VIP")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {

                if auth.paymentVerifying {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(JeffL10n.t("Verifying your payment with Jeff Lab...", fa: "در حال استعلام و تایید پرداخت از سرور Jeff..."))
                            .font(.footnote)
                        Spacer()
                    }
                    .padding(12)
                    .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                }

                if let res = auth.latestPaymentResult {
                    paymentResultBanner(res)
                }

                Picker("", selection: $tab) {
                    Text(JeffI18n.t("plans_tab")).tag(JeffChargeTab.plans)
                    Text(JeffI18n.t("usage_tab")).tag(JeffChargeTab.usage)
                    Text(JeffI18n.t("history_tab")).tag(JeffChargeTab.history)
                }
                .pickerStyle(.segmented)
                .onChange(of: tab) { newTab in
                    actionError = nil
                    if newTab == .history {
                        Task { await loadHistory() }
                    } else if newTab == .usage {
                        Task {
                            _ = await auth.fetchSubscriptionStatus()
                            if usageData == nil { await loadUsage(usageRange) }
                        }
                    } else if newTab == .plans, plansCatalog.isEmpty {
                        Task { await loadPlansCatalog() }
                    }
                }

                if let actionError, !actionError.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                        Text(actionError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.35), lineWidth: 1))
                }

                switch tab {
                case .plans:
                    plansSection
                case .usage:
                    usageSection
                case .history:
                    historySection
                }


            }
            .padding(16)
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(JeffI18n.t("subscription"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showCloseButton {
                ToolbarItem(placement: .topBarLeading) {
                    Button(JeffL10n.t("Close", fa: "بستن")) { dismiss() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task {
                        await loadPlansCatalog()
                        _ = await auth.fetchSubscriptionStatus()
                        if tab == .usage { await loadUsage(usageRange) }
                        await loadHistory()
                        await auth.syncAndProvision()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(plansLoading || usageLoading)
            }
        }
        .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
        .task {
            tab = initialTab
            await loadPlansCatalog()
            _ = await auth.fetchSubscriptionStatus()
            await loadHistory()
            if initialTab == .usage {
                await loadUsage(usageRange)
            }
            if auth.pendingPaymentOrderId != nil {
                await auth.verifyPendingPaymentAndSync()
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task {
                    if auth.pendingPaymentOrderId != nil {
                        await auth.verifyPendingPaymentAndSync()
                        await loadHistory()
                    } else {
                        await auth.syncAndProvision()
                    }
                }
            }
        }
    }

    private func paymentResultBanner(_ res: JeffPaymentStatusResult) -> some View {
        let ok = res.status == "verified"
        let cancelled = res.status == "cancelled"
        let pending = res.status == "pending"
        let accent: Color = ok ? .green : (cancelled ? .orange : (pending ? .blue : .red))
        let iconName = ok ? "checkmark.circle.fill" : (cancelled ? "xmark.circle.fill" : (pending ? "clock.fill" : "exclamationmark.triangle.fill"))
        let titleText: String = {
            if ok { return JeffL10n.t("Subscription Activated!", fa: "اشتراک شما فعال شد!") }
            if cancelled { return JeffL10n.t("Payment Cancelled", fa: "پرداخت لغو شد") }
            if pending { return JeffL10n.t("Payment Pending", fa: "در انتظار تایید بانک") }
            return JeffL10n.t("Payment Not Completed", fa: "پرداخت تکمیل نشد")
        }()
        let bodyText: String = {
            if ok {
                if res.orderId.uppercased().hasPrefix("JSUB-") {
                    return JeffL10n.t(
                        "Your Jeff 4.0 monthly subscription is now active! Ref ID: \(res.refId ?? res.orderId)",
                        fa: "اشتراک ماهانه Jeff 4.0 شما با موفقیت فعال شد! کد پیگیری: \(res.refId ?? res.orderId)"
                    )
                }
                return JeffL10n.t(
                    "Subscription updated! Ref ID: \(res.refId ?? res.orderId)",
                    fa: "اشتراک شما با موفقیت بروزرسانی شد! کد پیگیری: \(res.refId ?? res.orderId)"
                )
            }
            if cancelled {
                return JeffL10n.t(
                    "Payment was cancelled at the bank gateway. No amount was charged.",
                    fa: "عملیات پرداخت در درگاه بانکی لغو شد و مبلغی از حساب شما کسر نگردید."
                )
            }
            if pending {
                return JeffL10n.t(
                    "Waiting for bank confirmation. Check History to re-verify if you completed payment.",
                    fa: "در انتظار تایید نهایی شبکه بانکی است. در صورت پرداخت، از تب سوابق دکمه بررسی مجدد را بزنید."
                )
            }
            return JeffL10n.t(
                "The transaction could not be verified by the bank. If any amount was deducted, it will be refunded automatically within 72 hours.",
                fa: "تراکنش توسط شبکه بانکی تایید نشد. در صورت کسر وجه، مبلغ ظرف ۷۲ ساعت به‌صورت خودکار به حساب شما بازگردانده می‌شود."
            )
        }()
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: iconName)
                    .foregroundStyle(accent)
                Text(titleText)
                    .font(.subheadline.bold())
                    .foregroundStyle(accent)
                Spacer()
                Button(JeffL10n.t("Dismiss", fa: "بستن")) {
                    auth.clearPaymentBanner()
                }
                .font(.caption)
            }
            Text(bodyText)
                .font(.caption)
        }
        .padding(14)
        .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.45), lineWidth: 1))
    }

    private func localizeSubPhrase(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || isFa { return s }
        let hasFa = s.range(of: "[\u{0600}-\u{06FF}]", options: .regularExpression) != nil
        if !hasFa { return s }
        var out = JeffL10n.normalizeDigits(s)
            .replacingOccurrences(of: "\u{200C}", with: " ")
            .replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
        let pairs: [(String, String)] = [
            ("تولید و ویرایش پیشرفته", "Advanced creation & editing"),
            ("تولید و ویرایش گسترده", "Expanded creation & editing"),
            ("تولید و ویرایش کامل", "Full creation & editing"),
            ("محدودیت موقت", "Temporarily limited"),
            ("تولید و ویرایش", "Creation & editing"),
            ("بالاترین اولویت", "Highest priority"),
            ("اولویت استاندارد", "Standard priority"),
            ("اولویت ویژه", "Priority"),
            ("اولویت بالا", "High priority"),
            ("اولویت عادی", "Standard priority"),
            ("در دسترس نیست", "Not included"),
            ("حداکثر سرعت", "Maximum speed"),
            ("حداکثر کیفیت", "Maximum quality"),
            ("بسیار محدود", "Very limited"),
            ("بسیار سریع", "Very fast"),
            ("محدود موقت", "Temporarily limited"),
            ("ویرایش تصویر", "Image editing"),
            ("تولید تصویر", "Image creation"),
            ("تولید ویدیو", "Video generation"),
            ("تولید سبک", "Light generation"),
            ("پیشرفته تر", "Advanced"),
            ("گسترده تر", "Expanded"),
            ("در دسترس", "Available"),
            ("فوق سریع", "Ultra-fast"),
            ("سریع تر", "Faster"),
            ("حداکثری", "Maximum"),
            ("استاندارد", "Standard"),
            ("اقتصادی", "Essential"),
            ("غیرفعال", "Not included"),
            ("پیشرفته", "Advanced"),
            ("حرفه ای", "Pro"),
            ("نامحدود", "Unlimited"),
            ("حداکثر", "Maximum"),
            ("گسترده", "Expanded"),
            ("بالاتر", "Higher"),
            ("دقیقه", "m"),
            ("محدود", "Limited"),
            ("هفتگی", "weekly"),
            ("ساعت", "h"),
            ("سریع", "Fast"),
            ("ویژه", "Priority"),
            ("عادی", "Standard"),
            ("فعال", "Active"),
            ("پایه", "Basic"),
            ("بالا", "High"),
            ("روز", "d"),
            (" و ", " "),
        ]
        for (k, v) in pairs {
            out = out.replacingOccurrences(of: k, with: v)
        }
        out = out.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        if out.range(of: "[\u{0600}-\u{06FF}]", options: .regularExpression) != nil {
            let cleaned = out.replacingOccurrences(of: #"[\u{0600}-\u{06FF}]+"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned
        }
        return out
    }

    private func planSymbolName(_ key: String) -> String {
        switch key {
        case "free": return "circle.circle"
        case "go": return "chevron.up.2"
        case "plus": return "plus.square"
        case "pro": return "hexagon.fill"
        default: return "diamond.circle.fill"
        }
    }

    private func packShortName(_ pk: String) -> String {
        switch pk {
        case "jeff-4.0-lite": return "Lite"
        case "jeff-4.0-thund": return "Thund"
        case "jeff-4.0-max": return "Max"
        case "jeff-4.0-ultra": return "Ultra"
        default: return pk
        }
    }

    private func planSubtitle(_ p: JeffSubPlan) -> String {
        if isFa { return p.subtitleFa }
        switch p.planKey {
        case "free": return "Try Jeff 4.0"
        case "go": return "For everyday chat"
        case "plus": return "For everyday deep work"
        case "pro": return "For all-day work"
        default: return "For your longest tasks"
        }
    }

    private func planBullets(_ p: JeffSubPlan, prev: JeffSubPlan?) -> [String] {
        var list: [String] = []
        let q = localizeSubPhrase(p.quotaTierLabel)
        let img = localizeSubPhrase(p.imageAccess)
        let vid = localizeSubPhrase(p.videoAccess)
        let spd = localizeSubPhrase(p.speedLabel)
        let pri = localizeSubPhrase(p.priorityLabel)
        if prev == nil {
            list.append(isFa ? "\(q) در پنجره \(p.windowHours) ساعته و هفتگی*" : "\(q) every \(p.windowHours)h & weekly*")
            list.append(isFa ? "مدل‌ها: \(p.allowedPacks.map(packShortName).joined(separator: "، "))" : "Models: \(p.allowedPacks.map(packShortName).joined(separator: ", "))")
            if !img.isEmpty { list.append(isFa ? "تصویر: \(img)" : "Images: \(img)") }
            if p.allowPdfInput { list.append(isFa ? "تحلیل مستقیم PDF و اسناد" : "Direct PDF & document analysis") }
            list.append(JeffI18n.t("available_platforms"))
            return list
        }
        let prevPacks = Set(prev?.allowedPacks ?? [])
        let added = p.allowedPacks.filter { !prevPacks.contains($0) }
        list.append(isFa ? "\(q) در پنجره \(p.windowHours) ساعته و هفتگی*" : "\(q) every \(p.windowHours)h & weekly*")
        if !added.isEmpty {
            let names = added.map { "Jeff 4.0 \(packShortName($0))" }.joined(separator: isFa ? "، " : ", ")
            list.append(isFa ? "دسترسی به \(names)" : "Unlocks \(names)")
        }
        if !img.isEmpty && img != localizeSubPhrase(prev?.imageAccess ?? "") {
            list.append(isFa ? "تصویر و ویرایش: \(img)" : "Images: \(img)")
        }
        if p.allowAudioVideoInput && !(prev?.allowAudioVideoInput ?? false) {
            list.append(isFa ? "تحلیل فایل صوتی و ویدیویی" : "Audio & video file analysis")
        }
        if !spd.isEmpty && !pri.isEmpty {
            list.append(isFa ? "سرعت و صف: \(spd) · \(pri)" : "Speed & priority: \(spd) · \(pri)")
        }
        return list
    }

    @ViewBuilder
    private var plansSection: some View {
        if !plansCatalog.isEmpty {
            VStack(spacing: 12) {
                ForEach(Array(plansCatalog.enumerated()), id: \.element.id) { idx, plan in
                    let prevPlan: JeffSubPlan? = idx > 0 ? plansCatalog[idx - 1] : nil
                    let title = isFa ? (plan.titleFa.isEmpty ? plan.planKey : plan.titleFa) : (plan.titleEn.isEmpty ? plan.planKey.capitalized : plan.titleEn)
                    let isCur = auth.authenticated && plan.isCurrent
                    let isUltra = plan.planKey == "ultra"
                    let showPrice = plan.upgradeDiscountToman > 0 ? plan.subtotalToman : plan.priceToman

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            Image(systemName: planSymbolName(plan.planKey))
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(plan.isPopular ? Color.cyan : Color.primary)
                                .frame(width: 40, height: 40)
                                .background((plan.isPopular ? Color.cyan.opacity(0.14) : Color.secondary.opacity(0.14)), in: RoundedRectangle(cornerRadius: 11))
                            Spacer()
                            if isCur {
                                Text(JeffL10n.t("Active", fa: "فعال"))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 9).padding(.vertical, 4)
                                    .background(Color.green.opacity(0.16), in: Capsule())
                                    .foregroundStyle(.green)
                            } else if plan.isPopular {
                                Text(JeffL10n.t("Popular", fa: "پیشنهادی"))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 9).padding(.vertical, 4)
                                    .background(Color.cyan.opacity(0.16), in: Capsule())
                                    .foregroundStyle(.cyan)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                            Text(planSubtitle(plan))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            if plan.isFreePlan || plan.priceToman <= 0 {
                                Text(JeffL10n.t("Free", fa: "رایگان"))
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                Text(JeffL10n.t("Auto rolling reset", fa: "بازنشانی دوره‌ای خودکار"))
                                    .font(.caption2).foregroundStyle(.secondary)
                            } else {
                                HStack(alignment: .lastTextBaseline, spacing: 6) {
                                    Text(fmtNum(showPrice))
                                        .font(.system(size: 24, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                    Text(JeffL10n.t("Toman / mo", fa: "تومان / ماه"))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                if plan.upgradeDiscountToman > 0 {
                                    Text(JeffL10n.t(
                                        "Upgrade credit: -\(fmtNum(plan.upgradeDiscountToman)) Toman",
                                        fa: "تخفیف ارتقا: -\(fmtNum(plan.upgradeDiscountToman)) تومان"
                                    ))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                                }
                            }
                        }

                        Button {
                            if !plan.isFreePlan && !isCur {
                                Task { await launchSubscription(planKey: plan.planKey) }
                            }
                        } label: {
                            Group {
                                if payingTag == "sub:\(plan.planKey)" {
                                    ProgressView().tint(isCur ? .green : Color(UIColor.systemBackground))
                                } else if isCur {
                                    Text(JeffL10n.t("Current plan", fa: "پلن فعلی شما")).fontWeight(.semibold)
                                } else if plan.isFreePlan {
                                    Text(JeffL10n.t("Active by default", fa: "فعال به‌صورت پیش‌فرض")).fontWeight(.semibold)
                                } else {
                                    let verb = plan.upgradeDiscountToman > 0 ? JeffL10n.t("Upgrade to", fa: "ارتقا به") : JeffL10n.t("Get", fa: "انتخاب")
                                    Text("\(verb) \(title)").fontWeight(.bold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 43)
                            .background(
                                isCur ? Color.green.opacity(0.14) : (plan.isFreePlan ? Color.secondary.opacity(0.16) : Color.primary),
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                            .foregroundStyle(
                                isCur ? Color.green : (plan.isFreePlan ? Color.secondary : Color(UIColor.systemBackground))
                            )
                        }
                        .disabled(payingTag != nil || isCur || plan.isFreePlan)

                        Divider().opacity(0.5)

                        VStack(alignment: .leading, spacing: 7) {
                            if let prev = prevPlan {
                                let pName = isFa ? prev.titleFa : prev.titleEn
                                Text(JeffL10n.t("Everything in \(pName), plus:", fa: "همه امکانات \(pName)، به‌علاوه:"))
                                    .font(.caption.bold())
                            }
                            ForEach(planBullets(plan, prev: prevPlan), id: \.self) { line in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 2)
                                    Text(line)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16).stroke(
                            isCur ? Color.green.opacity(0.55) : (plan.isPopular ? Color.cyan.opacity(0.55) : (isUltra ? Color.primary.opacity(0.28) : Color.secondary.opacity(0.18))),
                            lineWidth: (isCur || plan.isPopular || isUltra) ? 1.4 : 0.8
                        )
                    )
                }

                Text(JeffL10n.t(
                    "* Allowances are tracked as percentages across rolling windows rather than fixed message, image, or video counts. Capacity adapts dynamically to task complexity and server load under fair-use policies.",
                    fa: "* سهمیه‌ها بر اساس درصد مصرف در پنجره‌های زمانی متحرک مدیریت می‌شوند و معادل تعداد ثابت پیام، تصویر یا ویدیو نیستند. ظرفیت مؤثر بسته به پیچیدگی درخواست و فشار سرور به‌صورت پویا تنظیم می‌شود."
                ))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
            }
        } else if plansLoading {
            VStack(spacing: 10) {
                ProgressView()
                Text(JeffL10n.t("Loading Jeff 4.0 plans...", fa: "در حال دریافت پلن‌های Jeff 4.0..."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 40)
        } else {
            VStack(spacing: 10) {
                Text(plansError ?? JeffL10n.t("Unable to load plans.", fa: "خطا در دریافت پلن‌ها."))
                    .font(.subheadline).multilineTextAlignment(.center)
                Button(JeffL10n.t("Retry", fa: "تلاش مجدد")) {
                    Task { await loadPlansCatalog() }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 30)
        }
    }

    @ViewBuilder
    private var usageSection: some View {
        let ranges: [(String, String)] = [
            ("1d", JeffL10n.t("1D", fa: "۱ روز")),
            ("7d", JeffL10n.t("7D", fa: "۷ روز")),
            ("30d", JeffL10n.t("30D", fa: "۳۰ روز")),
            ("90d", JeffL10n.t("90D", fa: "۹۰ روز")),
            ("1y", JeffL10n.t("1Y", fa: "۱ سال")),
            ("3y", JeffL10n.t("3Y", fa: "۳ سال")),
        ]

        VStack(alignment: .leading, spacing: 12) {
            if let s = auth.subscription, s.enrolled, s.planKey != "admin" {
                subscriptionUsageMetersCard(s)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ranges, id: \.0) { rk, title in
                        let sel = usageRange == rk
                        Button {
                            usageRange = rk
                            Task { await loadUsage(rk) }
                        } label: {
                            Text(title)
                                .font(.caption.weight(sel ? .bold : .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    sel ? Color.blue : Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .foregroundStyle(sel ? Color.white : Color.primary)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10).stroke(
                                        sel ? Color.blue : Color.secondary.opacity(0.25),
                                        lineWidth: 1
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if usageLoading && usageData == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
            } else if let data = usageData {
                let priPct = Int((auth.subscription?.primaryUsedPct ?? 0).rounded())
                let wkPct = Int((auth.subscription?.weeklyUsedPct ?? 0).rounded())
                let topShare: Int = {
                    let tot = max(1, data.byModel.reduce(Int64(0)) { $0 + $1.usedToman })
                    let mx = data.byModel.map(\.usedToman).max() ?? 0
                    return Int((Double(mx) * 100.0 / Double(tot)).rounded())
                }()
                HStack(spacing: 8) {
                    usageMetricCard(JeffI18n.pick(en: "Current Window", fa: "سهمیه پنجره"), "\(priPct)%")
                    usageMetricCard(JeffI18n.pick(en: "Weekly Share", fa: "سهمیه هفتگی"), "\(wkPct)%")
                    usageMetricCard(JeffI18n.pick(en: "Top Model", fa: "مدل اصلی"), "\(topShare)%")
                }

                usageBarChartCard(data)
                if !data.byModel.isEmpty {
                    usageModelsCard(data)
                }
            } else {
                VStack(spacing: 10) {
                    Text(usageError ?? JeffL10n.t("Unable to load usage data.", fa: "خطا در دریافت آمار مصرف."))
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                    Button(JeffL10n.t("Retry", fa: "تلاش مجدد")) {
                        Task { await loadUsage(usageRange) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            }
        }
    }


    private func subscriptionUsageMetersCard(_ s: JeffActiveSubscription) -> some View {
        let pTitle = isFa ? (s.titleFa.isEmpty ? s.planKey : s.titleFa) : (s.titleEn.isEmpty ? s.planKey.capitalized : s.titleEn)
        let showWarningBadge = (s.state != "normal")
        let stColor: Color = s.state == "light" ? .orange : .red
        let stText: String = s.state == "light"
            ? JeffL10n.t("Lightweight", fa: "حالت سبک موقت")
            : JeffL10n.t("Cap reached", fa: "سقف دوره تکمیل")

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(pTitle).font(.subheadline.bold())
                if showWarningBadge {
                    Text(stText)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(stColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(stColor)
                }
                Spacer()
            }


            subMeterRow(
                JeffL10n.t("\(s.primaryHours)h window", fa: "پنجره \(s.primaryHours) ساعته"),
                pct: s.primaryUsedPct,
                detail: s.primaryResetInFa.isEmpty ? "" : "\(JeffL10n.t("Resets:", fa: "بازنشانی:")) \(localizeSubPhrase(s.primaryResetInFa))\(s.primaryResetHHMM.isEmpty ? "" : " (\(s.primaryResetHHMM))")"
            )
            subMeterRow(
                JeffL10n.t("Weekly window", fa: "پنجره هفتگی"),
                pct: s.weeklyUsedPct,
                detail: s.weeklyResetInFa.isEmpty ? "" : "\(JeffL10n.t("Resets:", fa: "بازنشانی:")) \(localizeSubPhrase(s.weeklyResetInFa))"
            )
            subMeterRow(
                JeffL10n.t("Images & edits", fa: "تصویر و ویرایش"),
                pct: s.imageUsedPct,
                detail: "\(s.imageStatus == "available" ? JeffL10n.t("Available", fa: "در دسترس") : JeffL10n.t("Limited", fa: "محدود موقت")) · \(localizeSubPhrase(s.imageAccessLabel))"
            )
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func subMeterRow(_ title: String, pct: Double, detail: String) -> some View {
        let clamped = min(100.0, max(0.0, pct))
        let tint: Color = clamped >= 95 ? .red : (clamped >= 75 ? .orange : .cyan)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(clamped.rounded()))%").font(.caption.monospacedDigit().bold())
            }
            ProgressView(value: clamped, total: 100.0).tint(tint)
            if !detail.isEmpty {
                Text(detail).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private func usageMetricCard(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(.blue)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func usageBarChartCard(_ data: JeffUsageChartData) -> some View {
        let maxToman = data.buckets.map(\.usedToman).max() ?? 0
        let maxTokens = data.buckets.map(\.tokens).max() ?? 0
        let maxReqs = data.buckets.map(\.requests).max() ?? 0
        let hasAny = maxToman > 0 || maxTokens > 0 || maxReqs > 0
        let goldAccent = Color(red: 0.90, green: 0.72, blue: 0.36)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    JeffL10n.t("Usage Over Time", fa: "نمودار مصرف در بازه انتخابی"),
                    systemImage: "chart.bar.fill"
                )
                .font(.subheadline.bold())
                Spacer()
                if usageLoading {
                    ProgressView().scaleEffect(0.75)
                } else {
                    Text(JeffL10n.t("Tap any bar", fa: "لمس ستون"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if let idx = selectedBarIdx, idx >= 0, idx < data.buckets.count {
                let b = data.buckets[idx]
                HStack {
                    Text(b.label)
                        .font(.caption.bold())
                    Spacer()
                    Text("\(fmtToman(b.usedToman)) · \(fmtNum(Int64(b.requests))) · \(fmtCompactTokens(b.tokens))")
                        .font(.caption2.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            }

            if !hasAny {
                Text(JeffL10n.t("No usage recorded in this period.", fa: "در این بازه زمانی مصرفی ثبت نشده است."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            } else {
                GeometryReader { geo in
                    let maxH = max(10, geo.size.height)
                    HStack(alignment: .bottom, spacing: data.buckets.count > 20 ? 2 : 4) {
                        ForEach(data.buckets) { b in
                            let frac: CGFloat = {
                                if maxToman > 0 { return CGFloat(b.usedToman) / CGFloat(maxToman) }
                                if maxTokens > 0 { return CGFloat(b.tokens) / CGFloat(maxTokens) }
                                if maxReqs > 0 { return CGFloat(b.requests) / CGFloat(maxReqs) }
                                return 0
                            }()
                            let isSel = selectedBarIdx == b.index
                            let barH = frac > 0 ? max(8, maxH * frac) : 3
                            Button {
                                selectedBarIdx = isSel ? nil : b.index
                            } label: {
                                VStack {
                                    Spacer(minLength: 0)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(isSel ? goldAccent : (frac > 0 ? Color.blue : Color.secondary.opacity(0.22)))
                                        .frame(height: barH)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 140)

                if data.buckets.count >= 2 {
                    HStack {
                        Text(data.buckets.first?.label ?? "")
                        Spacer()
                        Text(data.buckets[data.buckets.count / 2].label)
                        Spacer()
                        Text(data.buckets.last?.label ?? "")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }



    private func usageModelsCard(_ data: JeffUsageChartData) -> some View {
        let totalM = max(1, data.byModel.reduce(Int64(0)) { $0 + $1.usedToman })
        let totalR = max(1, data.byModel.reduce(0) { $0 + $1.requests })
        return VStack(alignment: .leading, spacing: 11) {
            Text(JeffI18n.pick(en: "Usage by Model", fa: "سهم مصرف بر اساس مدل"))
                .font(.subheadline.bold())
            ForEach(data.byModel) { m in
                let usageRatio = min(1.0, max(0.0, Double(m.usedToman) / Double(totalM)))
                let usagePct = Int((usageRatio * 100.0).rounded())
                let reqPct = Int((min(1.0, max(0.0, Double(m.requests) / Double(totalR))) * 100.0).rounded())
                let tint = Color.primary.opacity(0.7)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(m.displayName)
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text(JeffI18n.pick(
                            en: "\(usagePct)% usage · \(reqPct)% reqs",
                            fa: "\(usagePct)٪ مصرف · \(reqPct)٪ درخواست"
                        ))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    ProgressView(value: usageRatio, total: 1.0)
                        .tint(tint)
                }
            }
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.07), lineWidth: 0.8))
    }

    @ViewBuilder
    private var historySection: some View {
        if historyLoading && invoices.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
        } else if invoices.isEmpty {
            Text(JeffL10n.t("No payment invoices yet.", fa: "هنوز صورت‌حسابی ثبت نشده است."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
        } else {
            VStack(spacing: 10) {
                ForEach(invoices) { inv in
                    let stColor: Color = inv.status == "verified" ? .green : (inv.status == "pending" ? .orange : .red)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(inv.orderId)
                                .font(.caption.monospaced().bold())
                            Text(JeffI18n.t("plan_badge"))
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.blue.opacity(0.14), in: Capsule())
                                .foregroundStyle(.blue)
                            Spacer()
                            Text(isFa && !inv.statusLabel.isEmpty ? inv.statusLabel : inv.status.capitalized)
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(stColor.opacity(0.15), in: Capsule())
                                .foregroundStyle(stColor)
                        }
                        HStack {
                            Text(fmtToman(inv.amountToman))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if !inv.createdAtJalali.isEmpty {
                                Text(inv.createdAtJalali)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        if let ref = inv.refId {
                            Text(JeffL10n.t("Ref ID: \(ref)", fa: "پیگیری: \(ref)"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if inv.canReverify {
                            Button {
                                Task {
                                    reverifyingId = inv.orderId
                                    _ = await auth.reverifyPayment(orderId: inv.orderId)
                                    reverifyingId = nil
                                    await loadHistory()
                                }
                            } label: {
                                Group {
                                    if reverifyingId == inv.orderId {
                                        ProgressView()
                                    } else {
                                        Text(JeffL10n.t("Re-verify Status", fa: "بررسی مجدد وضعیت"))
                                            .font(.caption.bold())
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.blue.opacity(0.5), lineWidth: 1))
                            }
                            .disabled(reverifyingId != nil)
                        }
                    }
                    .padding(12)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String, highlight: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(highlight ? .subheadline.bold() : .caption.weight(.semibold))
                .foregroundStyle(highlight ? .blue : .primary)
        }
    }

    private func loadPlansCatalog() async {
        plansLoading = true
        plansError = nil
        let res = await auth.fetchPlansCatalog(lang: apiLang)
        plansLoading = false
        switch res {
        case .success(let list): plansCatalog = list
        case .failure(let err): plansError = JeffL10n.localizeError(err.message)
        }
    }

    private func launchSubscription(planKey: String) async {
        actionError = nil
        payingTag = "sub:\(planKey)"
        let res = await auth.createSubscriptionOrder(planKey: planKey)
        payingTag = nil
        switch res {
        case .success(let order):
            await MainActor.run { UIApplication.shared.open(order.paymentUrl) }
        case .failure(let err):
            actionError = JeffL10n.localizeError(err.message)
        }
    }

    private func loadUsage(_ rk: String) async {
        usageLoading = true
        usageError = nil
        selectedBarIdx = nil
        let res = await auth.fetchUsageChart(range: rk, lang: apiLang)
        usageLoading = false
        switch res {
        case .success(let data):
            usageData = data
        case .failure(let err):
            usageError = JeffL10n.localizeError(err.message)
        }
    }

    private func loadHistory() async {
        historyLoading = true
        if case .success(let list) = await auth.fetchPaymentHistory() {
            invoices = list
        }
        historyLoading = false
    }

}

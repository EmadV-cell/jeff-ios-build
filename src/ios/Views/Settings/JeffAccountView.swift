import SwiftUI
import UIKit

struct JeffHomeCenterChargePillView: View {
    let onTap: () -> Void
    @ObservedObject private var auth = JeffLabAuthManager.shared

    private var needsTopUp: Bool {
        guard let w = auth.wallet else { return false }
        let isAdmin = auth.user?.role.lowercased() == "admin"
        return !isAdmin && !w.isPaidCustomer && w.balanceToman <= 0
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 14, weight: .semibold))
                Text(JeffL10n.t("Charge", fa: "شارژ حساب"))
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(needsTopUp ? Color(red: 0x0D/255, green: 0x15/255, blue: 0x1C/255) : Color(UIColor.label))
            .padding(.horizontal, 18)
            .frame(height: 48)
            .background(
                Capsule().fill(
                    needsTopUp
                        ? Color(red: 0xE6/255, green: 0xB8/255, blue: 0x5C/255)
                        : Color(UIColor.secondarySystemBackground)
                )
            )
            .overlay(
                Capsule().stroke(
                    needsTopUp
                        ? Color(red: 1.0, green: 0.85, blue: 0.52)
                        : Color.primary.opacity(0.16),
                    lineWidth: 1
                )
            )
            .shadow(color: .black.opacity(0.22), radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }
}

struct JeffAccountView: View {
    @ObservedObject private var auth = JeffLabAuthManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showLogoutConfirm = false
    @State private var refreshing = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Image("JeffBrandLogo")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 48, height: 48)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.blue.opacity(0.45), lineWidth: 1.5))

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
                                refreshing = false
                            }
                        } label: {
                            if refreshing || auth.loading {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .buttonStyle(.borderless)
                    }

                    if let wallet = auth.wallet {
                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(JeffL10n.t("Wallet Balance", fa: "موجودی کیف پول"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(JeffL10n.formatBalance(wallet))
                                    .font(.title3.bold())
                            }
                            Spacer()
                            let validityText = JeffL10n.formatValidity(wallet.validityLabel)
                            if !validityText.isEmpty {
                                Text(validityText)
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.blue.opacity(0.14), in: Capsule())
                                    .foregroundStyle(.blue)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(JeffL10n.t("Quota Energy", fa: "انرژی مصرفی"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(wallet.energyPercent)%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(wallet.energyPercent), total: 100.0)
                                .tint(.blue)
                        }
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text(JeffL10n.t("Jeff Lab Account", fa: "حساب کاربری Jeff Lab"))
            }

            Section {
                NavigationLink {
                    JeffChargeAccountView()
                } label: {
                    Label(
                        JeffL10n.t("Charge Your Account", fa: "شارژ حساب کاربری"),
                        systemImage: "creditcard.fill"
                    )
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.blue)
                }

                HStack {
                    Text(JeffL10n.t("Synced Models", fa: "مدل‌های فعال"))
                    Spacer()
                    Text("\(auth.models.count)")
                        .foregroundStyle(.secondary)
                }

                if let privacyURL = URL(string: "https://jefflab.ir/privacy") {
                    Link(destination: privacyURL) {
                        HStack {
                            Label(
                                JeffL10n.t("Terms & Privacy Policy", fa: "قوانین و حریم خصوصی"),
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
                        Label(JeffL10n.t("Sign Out", fa: "خروج از حساب"), systemImage: "rectangle.portrait.and.arrow.right")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(JeffL10n.t("Jeff Account", fa: "حساب کاربری Jeff"))
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, JeffL10n.isPersian ? .rightToLeft : .leftToRight)
        .task {
            if auth.pendingPaymentOrderId != nil {
                await auth.verifyPendingPaymentAndSync()
            } else {
                await auth.syncAndProvision()
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task {
                    if auth.pendingPaymentOrderId != nil {
                        await auth.verifyPendingPaymentAndSync()
                    } else {
                        await auth.syncAndProvision()
                    }
                }
            }
        }
        .alert(
            JeffL10n.t("Sign Out of Jeff?", fa: "خروج از حساب Jeff؟"),
            isPresented: $showLogoutConfirm
        ) {
            Button(JeffL10n.t("Cancel", fa: "انصراف"), role: .cancel) {}
            Button(JeffL10n.t("Sign Out", fa: "خروج"), role: .destructive) {
                Task { await auth.logout() }
            }
        } message: {
            Text(JeffL10n.t(
                "Your local Jeff API credentials will be removed from this device.",
                fa: "اطلاعات نشست و کلید دسترسی Jeff از این دستگاه حذف خواهد شد."
            ))
        }
    }
}

// MARK: - In-App Charge & Usage Analytics Screen (1D..3Y Chart + Live Server Pricing)

enum JeffChargeTab: Int {
    case plans = 0
    case custom = 1
    case usage = 2
    case history = 3
}

struct JeffChargeAccountView: View {
    var showCloseButton: Bool = false
    var initialTab: JeffChargeTab = .plans

    @ObservedObject private var auth = JeffLabAuthManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss

    @State private var tab: JeffChargeTab = .plans
    @State private var quote: JeffPricingQuote? = nil
    @State private var quoteLoading = true
    @State private var quoteError: String? = nil

    @State private var customInput = ""
    @State private var selectedPresetUsd: Double? = 15.0
    @State private var debounceTask: Task<Void, Never>? = nil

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
                walletHeaderCard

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
                    Text(JeffL10n.t("Plans", fa: "بسته‌ها")).tag(JeffChargeTab.plans)
                    Text(JeffL10n.t("Custom", fa: "دلخواه")).tag(JeffChargeTab.custom)
                    Text(JeffL10n.t("Usage", fa: "مصرف")).tag(JeffChargeTab.usage)
                    Text(JeffL10n.t("History", fa: "سوابق")).tag(JeffChargeTab.history)
                }
                .pickerStyle(.segmented)
                .onChange(of: tab) { newTab in
                    actionError = nil
                    if newTab == .history {
                        Task { await loadHistory() }
                    } else if newTab == .usage && usageData == nil {
                        Task { await loadUsage(usageRange) }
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
                case .custom:
                    customSection
                case .usage:
                    usageSection
                case .history:
                    historySection
                }


            }
            .padding(16)
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(JeffL10n.t("Charge Your Account", fa: "شارژ حساب کاربری"))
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
                        await loadQuote(usd: selectedPresetUsd ?? 15.0, syncField: false)
                        if tab == .usage { await loadUsage(usageRange) }
                        await loadHistory()
                        await auth.syncAndProvision()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(quoteLoading || usageLoading)
            }
        }
        .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
        .task {
            tab = initialTab
            await loadQuote(usd: 15.0, syncField: true)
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

    private var walletHeaderCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(auth.wallet.map { JeffL10n.formatBalance($0) } ?? (isFa ? "۰ تومان" : "0 Toman"))
                    .font(.title3.bold())
                    .foregroundStyle(.blue)
                Spacer()
                Text(JeffL10n.t("3-Year Validity", fa: "۳ سال اعتبار"))
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.14), in: Capsule())
                    .foregroundStyle(.blue)
            }
            Text(JeffL10n.t(
                "3-year wallet for Jeff App — no monthly expiration.",
                fa: "کیف پول ۳ ساله اختصاصی اپلیکیشن Jeff — بدون انقضای ماهانه."
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func paymentResultBanner(_ res: JeffPaymentStatusResult) -> some View {
        let ok = res.status == "verified"
        let cancelled = res.status == "cancelled"
        let pending = res.status == "pending"
        let accent: Color = ok ? .green : (cancelled ? .orange : (pending ? .blue : .red))
        let iconName = ok ? "checkmark.circle.fill" : (cancelled ? "xmark.circle.fill" : (pending ? "clock.fill" : "exclamationmark.triangle.fill"))
        let titleText: String = {
            if ok { return JeffL10n.t("Payment Verified & Wallet Charged!", fa: "پرداخت تایید شد و حساب شارژ گردید!") }
            if cancelled { return JeffL10n.t("Payment Cancelled", fa: "پرداخت لغو شد") }
            if pending { return JeffL10n.t("Payment Pending", fa: "در انتظار تایید بانک") }
            return JeffL10n.t("Payment Not Completed", fa: "پرداخت تکمیل نشد")
        }()
        let bodyText: String = {
            if ok {
                return JeffL10n.t(
                    "+\(fmtNum(res.creditedToman)) Toman added to your 3-year wallet. Ref ID: \(res.refId ?? res.orderId)",
                    fa: "مبلغ +\(fmtNum(res.creditedToman)) تومان با ۳ سال اعتبار به کیف پول شما اضافه شد. کد پیگیری: \(res.refId ?? res.orderId)"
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

    @ViewBuilder
    private var plansSection: some View {
        if let q = quote {
            VStack(spacing: 12) {
                ForEach(q.plans) { plan in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(planTitle(plan.planKey))
                                .font(.headline)
                            Spacer()
                            if plan.isPopular {
                                Text(JeffL10n.t("Popular", fa: "پیشنهادی"))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.blue, in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }

                        HStack(alignment: .lastTextBaseline) {
                            Text(fmtToman(plan.subtotalToman))
                                .font(.title2.bold())
                                .foregroundStyle(.blue)
                            Spacer()
                            Text(JeffL10n.t("\(plan.concurrency)x concurrent", fa: "\(plan.concurrency) همزمانی"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            if !plan.modelEstimates.isEmpty {
                                ForEach(plan.modelEstimates) { est in
                                    let unitLabel = est.shortUnit.isEmpty ? JeffL10n.t("chats", fa: "گفتگو") : est.shortUnit
                                    Text("\(est.displayName): ≈ \(fmtNum(Int64(est.estimatedCount))) \(unitLabel)")
                                }
                            } else {
                                if plan.clearMessages > 0 {
                                    Text(JeffL10n.t(
                                        "Clear: ~\(fmtNum(Int64(plan.clearMessages))) chats",
                                        fa: "Clear: ≈ \(fmtNum(Int64(plan.clearMessages))) گفتگو"
                                    ))
                                }
                                if plan.deepTasks > 0 {
                                    Text(JeffL10n.t(
                                        "Deep: ~\(fmtNum(Int64(plan.deepTasks))) coding",
                                        fa: "Deep: ≈ \(fmtNum(Int64(plan.deepTasks))) کدنویسی"
                                    ))
                                }
                                if plan.maxAnalyses > 0 {
                                    Text(JeffL10n.t(
                                        "Max: ~\(fmtNum(Int64(plan.maxAnalyses))) analyses",
                                        fa: "Max: ≈ \(fmtNum(Int64(plan.maxAnalyses))) تحلیل"
                                    ))
                                }
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        Button {
                            Task {
                                await launchPayment(planKey: plan.planKey, tag: "plan:\(plan.planKey)")
                            }
                        } label: {
                            Group {
                                if payingTag == "plan:\(plan.planKey)" {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(JeffL10n.t("Charge Now", fa: "شارژ بسته"))
                                        .fontWeight(.bold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color.blue, in: RoundedRectangle(cornerRadius: 11))
                            .foregroundStyle(.white)
                        }
                        .disabled(payingTag != nil)
                    }
                    .padding(14)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14).stroke(
                            plan.isPopular ? Color.blue : Color.secondary.opacity(0.2),
                            lineWidth: plan.isPopular ? 1.6 : 0.8
                        )
                    )
                }
            }
        } else if quoteLoading {
            VStack(spacing: 10) {
                ProgressView()
                Text(JeffL10n.t("Fetching live pricing from Jeff Lab...", fa: "در حال دریافت قیمت‌های زنده از Jeff Lab..."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else {
            VStack(spacing: 10) {
                Text(quoteError ?? JeffL10n.t("Unable to fetch pricing.", fa: "خطا در دریافت قیمت‌ها."))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                Button(JeffL10n.t("Retry", fa: "تلاش مجدد")) {
                    Task { await loadQuote(usd: 15.0, syncField: true) }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 30)
        }
    }

    @ViewBuilder
    private var customSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(JeffL10n.t("Base top-up amount (Toman)", fa: "مبلغ پایه شارژ (به تومان)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(
                    JeffL10n.t("Enter amount in Toman", fa: "مبلغ را به تومان وارد کنید"),
                    text: $customInput
                )
                .keyboardType(.numberPad)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                .onChange(of: customInput) { newVal in
                    let clean = String(asciiDigits(newVal).prefix(10))
                    if clean != newVal { customInput = clean }
                    actionError = nil
                    if let n = Int64(clean), n >= 50_000 {
                        debounceTask?.cancel()
                        debounceTask = Task {
                            try? await Task.sleep(nanoseconds: 320_000_000)
                            if !Task.isCancelled {
                                await loadQuote(toman: n, syncField: false)
                            }
                        }
                    }
                }
            }

            if let q = quote {
                Text(JeffL10n.t(
                    "Minimum amount: \(fmtNum(q.minToman)) Toman",
                    fa: "حداقل مبلغ پایه: \(fmtNum(q.minToman)) تومان"
                ))
                .font(.caption)
                .foregroundStyle(.blue)

                let row1: [(Double, Int64, String)] = [
                    (3, q.presetMin3, JeffL10n.t("Min", fa: "حداقل")),
                    (5, q.presetStarter5, JeffL10n.t("Starter", fa: "پایه")),
                    (15, q.presetPro15, JeffL10n.t("Pro VIP", fa: "حرفه‌ای")),
                ]
                let row2: [(Double, Int64, String)] = [
                    (25, q.presetCustom25, JeffL10n.t("Special", fa: "ویژه")),
                    (35, q.presetSuper35, JeffL10n.t("Super VIP", fa: "سوپر")),
                    (70, q.presetUltra70, JeffL10n.t("Ultra VIP", fa: "اولترا")),
                ]
                ForEach([row1, row2].indices, id: \.self) { rIdx in
                    let items = rIdx == 0 ? row1 : row2
                    HStack(spacing: 8) {
                        ForEach(items.indices, id: \.self) { cIdx in
                            let item = items[cIdx]
                            let selected = selectedPresetUsd == item.0
                            Button {
                                selectedPresetUsd = item.0
                                debounceTask?.cancel()
                                if item.1 > 0 { customInput = "\(item.1)" }
                                Task { await loadQuote(usd: item.0, syncField: true) }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(fmtNum(item.1))
                                        .font(.caption.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                    Text(item.2)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    selected ? Color.blue.opacity(0.18) : Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10).stroke(
                                        selected ? Color.blue : Color.secondary.opacity(0.2),
                                        lineWidth: 1
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(spacing: 8) {
                    summaryRow(JeffL10n.t("Base top-up amount", fa: "مبلغ پایه شارژ"), fmtToman(q.subtotalToman))
                    summaryRow(JeffL10n.t("Bank gateway fee share", fa: "سهم کارمزد درگاه بانکی"), fmtToman(q.taxToman))
                    summaryRow(JeffL10n.t("Payable at bank gateway", fa: "مبلغ قابل پرداخت در درگاه"), fmtToman(q.payableToman))
                    Divider()
                    summaryRow(JeffL10n.t("3-year wallet credit", fa: "اعتبار افزوده‌شده (۳ ساله)"), "+\(fmtToman(q.creditedToman))", highlight: true)
                    if !q.unlockedTierName.isEmpty {
                        Text(q.unlockedTierName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(14)
                .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                Button {
                    let entered = Int64(asciiDigits(customInput)) ?? 0
                    if entered < q.minToman {
                        actionError = JeffL10n.t(
                            "Minimum base top-up amount is \(fmtNum(q.minToman)) Toman.",
                            fa: "حداقل مبلغ پایه شارژ \(fmtNum(q.minToman)) تومان است."
                        )
                    } else {
                        Task { await launchPayment(amountToman: entered, tag: "custom") }
                    }
                } label: {
                    Group {
                        if payingTag == "custom" || quoteLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text(JeffL10n.t("Pay Online & Charge Instantly", fa: "پرداخت آنلاین و شارژ آنی حساب"))
                                .fontWeight(.bold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)
                }
                .disabled(payingTag != nil || quoteLoading)

                if !q.capacities.isEmpty {
                    Text(JeffL10n.t("Estimated usage capacity", fa: "برآورد ظرفیت استفاده با این مبلغ"))
                        .font(.subheadline.bold())
                        .padding(.top, 4)

                    ForEach(q.capacities) { cap in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(cap.displayName)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.blue)
                                Spacer()
                                Text("≈ \(fmtNum(Int64(cap.estimatedCount))) \(cap.shortUnit)")
                                    .font(.caption.bold())
                            }
                            if !cap.description.isEmpty {
                                Text(cap.description)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(12)
                        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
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
                HStack(spacing: 8) {
                    usageMetricCard(JeffL10n.t("Total Spend", fa: "مجموع مصرف"), fmtToman(data.totalToman))
                    usageMetricCard(JeffL10n.t("Requests", fa: "درخواست‌ها"), fmtNum(Int64(data.totalRequests)))
                    usageMetricCard(JeffL10n.t("Tokens", fa: "توکن‌ها"), fmtCompactTokens(data.totalTokens))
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
        return VStack(alignment: .leading, spacing: 10) {
            Text(JeffL10n.t("Usage by Model", fa: "تفکیک مصرف بر اساس مدل"))
                .font(.subheadline.bold())
            ForEach(data.byModel) { m in
                let ratio = min(1.0, max(0.0, Double(m.usedToman) / Double(totalM)))
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(m.displayName)
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("\(fmtToman(m.usedToman)) · \(fmtNum(Int64(m.requests)))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: ratio, total: 1.0)
                        .tint(.blue)
                }
            }
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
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

    private func loadQuote(toman: Int64? = nil, usd: Double? = nil, syncField: Bool) async {
        quoteLoading = true
        quoteError = nil
        let res = await auth.fetchPricingQuote(toman: toman, usd: usd, lang: apiLang)
        quoteLoading = false
        switch res {
        case .success(let q):
            quote = q
            if syncField || customInput.isEmpty {
                customInput = "\(q.subtotalToman)"
            }
        case .failure(let err):
            quoteError = JeffL10n.localizeError(err.message)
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

    private func launchPayment(planKey: String? = nil, amountToman: Int64? = nil, tag: String) async {
        actionError = nil
        payingTag = tag
        let res = await auth.createAppPaymentOrder(
            planKey: planKey,
            amountToman: amountToman,
            idempotencyKey: UUID().uuidString.lowercased()
        )
        payingTag = nil
        switch res {
        case .success(let order):
            await MainActor.run {
                UIApplication.shared.open(order.paymentUrl)
            }
        case .failure(let err):
            actionError = JeffL10n.localizeError(err.message)
        }
    }
}

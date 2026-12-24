import SwiftUI
import UIKit
import ImageIO
import Combine

// MARK: - Jeff 4.0 Multi-Language Engine (Auto System Locale + App Override)
extension Notification.Name {
    static let jeffOpenSubscriptionSheet = Notification.Name("jeffOpenSubscriptionSheet")
    static let jeffOpenVideoURL = Notification.Name("jeffOpenVideoURL")
}

enum JeffI18n {
    static var langCode: String {
        let appLang = (UserDefaults.standard.string(forKey: "appLanguage") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let raw = appLang.isEmpty ? (Locale.preferredLanguages.first?.lowercased() ?? "en") : appLang
        let code = raw.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en"
        return code
    }

    static var isPersian: Bool { langCode == "fa" }
    static var isRTL: Bool { langCode == "fa" || langCode == "ar" }

    static func t(_ key: String) -> String {
        let c = langCode
        if let dict = table[key] {
            return dict[c] ?? dict["en"] ?? key
        }
        return key
    }

    static func pick(en: String, fa: String, ar: String? = nil, tr: String? = nil, ru: String? = nil,
                     de: String? = nil, fr: String? = nil, es: String? = nil, zh: String? = nil,
                     ja: String? = nil, ko: String? = nil) -> String {
        switch langCode {
        case "fa": return fa
        case "ar": return ar ?? en
        case "tr": return tr ?? en
        case "ru": return ru ?? en
        case "de": return de ?? en
        case "fr": return fr ?? en
        case "es": return es ?? en
        case "zh": return zh ?? en
        case "ja": return ja ?? en
        case "ko": return ko ?? en
        default: return en
        }
    }

    private static let table: [String: [String: String]] = [
        "subscription": [
            "en": "Subscription", "fa": "اشتراک", "ar": "الاشتراك", "tr": "Abonelik", "ru": "Подписка",
            "de": "Abonnement", "fr": "Abonnement", "es": "Suscripción", "zh": "订阅", "ja": "サブスクリプション", "ko": "구독"
        ],
        "subscription_sub": [
            "en": "Plans, limits & usage analytics", "fa": "پلن‌ها، سهمیه و آمار مصرف", "ar": "الخطط والحدود والاستخدام",
            "tr": "Planlar, limitler ve kullanım", "ru": "Тарифы, лимиты и статистика", "de": "Pläne, Limits & Nutzung",
            "fr": "Forfaits, limites et usage", "es": "Planes, límites y uso", "zh": "方案、额度与用量", "ja": "プラン・上限・利用状況", "ko": "요금제, 한도 및 사용량"
        ],
        "account_footer": [
            "en": "Manage your Jeff Lab account, active subscription plan, and usage analytics.",
            "fa": "مدیریت حساب کاربری Jeff Lab، پلن اشتراک فعال و آمار مصرف.",
            "ar": "إدارة حساب Jeff Lab واشتراكك النشط وتحليلات الاستخدام.",
            "tr": "Jeff Lab hesabınızı, aktif planınızı ve kullanım istatistiklerinizi yönetin.",
            "ru": "Управление аккаунтом Jeff Lab, активным тарифом и статистикой.",
            "de": "Verwalte dein Jeff Lab Konto, aktives Abo und Nutzungsanalysen.",
            "fr": "Gérez votre compte Jeff Lab, votre forfait actif et votre usage.",
            "es": "Gestiona tu cuenta Jeff Lab, plan activo y analíticas de uso.",
            "zh": "管理你的 Jeff Lab 账户、当前订阅与用量统计。",
            "ja": "Jeff Labアカウント、契約プラン、利用状況を管理します。",
            "ko": "Jeff Lab 계정, 활성 요금제 및 사용량을 관리하세요."
        ],
        "upgrade": [
            "en": "Upgrade", "fa": "ارتقا", "ar": "ترقية", "tr": "Yükselt", "ru": "Улучшить",
            "de": "Upgrade", "fr": "Mettre à niveau", "es": "Mejorar", "zh": "升级", "ja": "アップグレード", "ko": "업그레이드"
        ],
        "manage_plan": [
            "en": "Manage Plan", "fa": "مدیریت اشتراک", "ar": "إدارة الخطة", "tr": "Planı Yönet", "ru": "Управление тарифом",
            "de": "Plan verwalten", "fr": "Gérer le forfait", "es": "Gestionar plan", "zh": "管理方案", "ja": "プラン管理", "ko": "요금제 관리"
        ],
        "current_plan": [
            "en": "Current Plan", "fa": "پلن فعلی", "ar": "الخطة الحالية", "tr": "Mevcut Plan", "ru": "Текущий тариф",
            "de": "Aktueller Plan", "fr": "Forfait actuel", "es": "Plan actual", "zh": "当前方案", "ja": "現在のプラン", "ko": "현재 요금제"
        ],
        "plans_tab": [
            "en": "Plans", "fa": "پلن‌ها", "ar": "الخطط", "tr": "Planlar", "ru": "Тарифы",
            "de": "Pläne", "fr": "Forfaits", "es": "Planes", "zh": "方案", "ja": "プラン", "ko": "요금제"
        ],
        "usage_tab": [
            "en": "Usage", "fa": "مصرف", "ar": "الاستخدام", "tr": "Kullanım", "ru": "Расход",
            "de": "Nutzung", "fr": "Usage", "es": "Uso", "zh": "用量", "ja": "利用状況", "ko": "사용량"
        ],
        "history_tab": [
            "en": "History", "fa": "سوابق", "ar": "السجل", "tr": "Geçmiş", "ru": "История",
            "de": "Verlauf", "fr": "Historique", "es": "Historial", "zh": "记录", "ja": "履歴", "ko": "내역"
        ],
        "plan_badge": [
            "en": "Plan", "fa": "اشتراک", "ar": "خطة", "tr": "Plan", "ru": "Тариф",
            "de": "Plan", "fr": "Forfait", "es": "Plan", "zh": "订阅", "ja": "プラン", "ko": "플랜"
        ],
        "active": [
            "en": "Active", "fa": "فعال", "ar": "نشط", "tr": "Aktif", "ru": "Активен",
            "de": "Aktiv", "fr": "Actif", "es": "Activo", "zh": "生效中", "ja": "有効", "ko": "활성"
        ],
        "available_platforms": [
            "en": "Available on iOS, Android & Desktop", "fa": "در دسترس روی iOS، اندروید و دسکتاپ",
            "ar": "متوفر على iOS و Android وسطح المكتب", "tr": "iOS, Android ve Masaüstünde kullanılabilir",
            "ru": "Доступно на iOS, Android и ПК", "de": "Verfügbar für iOS, Android & Desktop",
            "fr": "Disponible sur iOS, Android et bureau", "es": "Disponible en iOS, Android y escritorio",
            "zh": "支持 iOS、Android 与桌面端", "ja": "iOS・Android・デスクトップ対応", "ko": "iOS, Android 및 데스크톱 지원"
        ],
        "browser": [
            "en": "Browser", "fa": "مرورگر", "ar": "المتصفح", "tr": "Tarayıcı", "ru": "Браузер",
            "de": "Browser", "fr": "Navigateur", "es": "Navegador", "zh": "浏览器", "ja": "ブラウザ", "ko": "브라우저"
        ],
        "choose_model": [
            "en": "Choose Model", "fa": "انتخاب مدل", "ar": "اختر النموذج", "tr": "Model Seç", "ru": "Выбор модели",
            "de": "Modell wählen", "fr": "Choisir un modèle", "es": "Elegir modelo", "zh": "选择模型", "ja": "モデルを選択", "ko": "모델 선택"
        ],
        "mode_chat": [
            "en": "Chat", "fa": "چت", "ar": "دردشة", "tr": "Sohbet", "ru": "Чат",
            "de": "Chat", "fr": "Chat", "es": "Chat", "zh": "对话", "ja": "チャット", "ko": "채팅"
        ],
        "mode_do": [
            "en": "Do", "fa": "انجام", "ar": "تنفيذ", "tr": "Yap", "ru": "Действие",
            "de": "Ausführen", "fr": "Agir", "es": "Hacer", "zh": "执行", "ja": "実行", "ko": "실행"
        ],
        "mode_chat_full": [
            "en": "Chat Mode", "fa": "حالت چت", "ar": "وضع الدردشة", "tr": "Sohbet Modu", "ru": "Режим чата",
            "de": "Chat-Modus", "fr": "Mode Chat", "es": "Modo Chat", "zh": "对话模式", "ja": "チャットモード", "ko": "채팅 모드"
        ],
        "mode_do_full": [
            "en": "Do Mode", "fa": "حالت انجام", "ar": "وضع التنفيذ", "tr": "İşlem Modu", "ru": "Режим действий",
            "de": "Aktionsmodus", "fr": "Mode Action", "es": "Modo Acción", "zh": "执行模式", "ja": "実行モード", "ko": "실행 모드"
        ],
        "mode_chat_desc": [
            "en": "Fast direct chat without background tools", "fa": "گفتگوی سریع و سبک بدون ابزارهای پس‌زمینه",
            "ar": "دردشة سريعة ومباشرة بدون أدوات خلفية", "tr": "Arka plan araçları olmadan hızlı sohbet",
            "ru": "Быстрый прямой чат без фоновых инструментов", "de": "Schneller Chat ohne Hintergrund-Tools",
            "fr": "Chat direct et rapide sans outils", "es": "Chat rápido sin herramientas en segundo plano",
            "zh": "快速直接对话，不启用后台工具", "ja": "バックグラウンドツールを使わない高速チャット", "ko": "백그라운드 도구 없는 빠른 직접 채팅"
        ],
        "mode_do_desc": [
            "en": "Files, browser & full agent tools ready", "fa": "فایل، مرورگر و ابزارهای کامل ایجنت آماده است",
            "ar": "الملفات والمتصفح وأدوات الوكيل جاهزة", "tr": "Dosyalar, tarayıcı ve tam ajan araçları hazır",
            "ru": "Файлы, браузер и инструменты агента готовы", "de": "Dateien, Browser & Agent-Tools bereit",
            "fr": "Fichiers, navigateur et outils agent prêts", "es": "Archivos, navegador y agente listos",
            "zh": "文件、浏览器与完整智能体工具已就绪", "ja": "ファイル・ブラウザ・エージェントツール待機中", "ko": "파일, 브라우저 및 전체 에이전트 도구 준비됨"
        ],
        "retry": [
            "en": "Retry", "fa": "تلاش مجدد", "ar": "إعادة المحاولة", "tr": "Tekrar dene", "ru": "Повторить",
            "de": "Erneut", "fr": "Réessayer", "es": "Reintentar", "zh": "重试", "ja": "再試行", "ko": "다시 시도"
        ],
        "err_limit": [
            "en": "You've reached your plan limit. Upgrade your plan to continue.",
            "fa": "سقف سهمیه پلن شما به پایان رسیده است. برای ادامه، اشتراک خود را ارتقا دهید.",
            "ar": "لقد وصلت إلى حد خطتك. قم بالترقية للمتابعة.",
            "tr": "Plan limitinize ulaştınız. Devam etmek için planınızı yükseltin.",
            "ru": "Лимит тарифа исчерпан. Улучшите план, чтобы продолжить.",
            "de": "Planlimit erreicht. Upgrade deinen Plan, um fortzufahren.",
            "fr": "Limite du forfait atteinte. Mettez à niveau pour continuer.",
            "es": "Alcanzaste el límite de tu plan. Mejora tu plan para continuar.",
            "zh": "已达到当前方案上限，请升级方案以继续使用。",
            "ja": "プランの上限に達しました。続けるにはアップグレードしてください。",
            "ko": "요금제 한도에 도달했습니다. 계속하려면 업그레이드하세요."
        ],
        "err_rate": [
            "en": "Too many requests right now. Please wait a moment and retry.",
            "fa": "تعداد درخواست‌ها زیاد است. چند لحظه صبر کنید و دوباره امتحان کنید.",
            "ar": "طلبات كثيرة جداً حالياً. انتظر لحظة وأعد المحاولة.",
            "tr": "Şu anda çok fazla istek var. Biraz bekleyip tekrar deneyin.",
            "ru": "Слишком много запросов. Подождите немного и повторите.",
            "de": "Zu viele Anfragen. Bitte kurz warten und erneut versuchen.",
            "fr": "Trop de requêtes. Patientez un instant et réessayez.",
            "es": "Demasiadas solicitudes. Espera un momento y reintenta.",
            "zh": "请求过于频繁，请稍后重试。",
            "ja": "リクエストが多すぎます。少し待って再試行してください。",
            "ko": "요청이 너무 많습니다. 잠시 후 다시 시도하세요."
        ],
        "err_network": [
            "en": "Connection interrupted. Check your internet and try again.",
            "fa": "اتصال اینترنت برقرار نیست یا قطع شد. شبکه را بررسی و دوباره تلاش کنید.",
            "ar": "انقطع الاتصال. تحقق من الإنترنت وأعد المحاولة.",
            "tr": "Bağlantı kesildi. İnternetinizi kontrol edip tekrar deneyin.",
            "ru": "Соединение прервано. Проверьте интернет и повторите.",
            "de": "Verbindung unterbrochen. Prüfe dein Internet und versuche es erneut.",
            "fr": "Connexion interrompue. Vérifiez votre réseau et réessayez.",
            "es": "Conexión interrumpida. Revisa tu internet e inténtalo de nuevo.",
            "zh": "网络连接中断，请检查网络后重试。",
            "ja": "接続が中断されました。ネット環境を確認して再試行してください。",
            "ko": "연결이 끊어졌습니다. 인터넷을 확인 후 다시 시도하세요."
        ],
        "err_auth": [
            "en": "Your session expired. Please sign in again to continue.",
            "fa": "نشست کاربری شما منقضی شده است. لطفاً دوباره وارد شوید.",
            "ar": "انتهت جلستك. يرجى تسجيل الدخول مرة أخرى.",
            "tr": "Oturumunuz sona erdi. Devam etmek için tekrar giriş yapın.",
            "ru": "Сессия истекла. Войдите снова, чтобы продолжить.",
            "de": "Deine Sitzung ist abgelaufen. Bitte melde dich erneut an.",
            "fr": "Votre session a expiré. Veuillez vous reconnecter.",
            "es": "Tu sesión expiró. Vuelve a iniciar sesión para continuar.",
            "zh": "登录已过期，请重新登录以继续。",
            "ja": "セッションの有効期限が切れました。再度ログインしてください。",
            "ko": "세션이 만료되었습니다. 다시 로그인해 주세요."
        ],
        "err_server": [
            "en": "Jeff is temporarily busy. Please try again shortly.",
            "fa": "سرور Jeff موقتاً شلوغ است. چند لحظه دیگر دوباره تلاش کنید.",
            "ar": "خادم Jeff مشغول مؤقتاً. يرجى المحاولة بعد قليل.",
            "tr": "Jeff şu anda geçici olarak meşgul. Kısa süre sonra tekrar deneyin.",
            "ru": "Сервер Jeff временно занят. Повторите попытку чуть позже.",
            "de": "Jeff ist vorübergehend ausgelastet. Bitte gleich erneut versuchen.",
            "fr": "Jeff est temporairement occupé. Réessayez bientôt.",
            "es": "Jeff está ocupado temporalmente. Reintenta en breve.",
            "zh": "Jeff 服务暂时繁忙，请稍后再试。",
            "ja": "Jeffは一時的に混み合っています。少し待ってから再試行してください。",
            "ko": "Jeff 서버가 일시적으로 혼잡합니다. 잠시 후 다시 시도하세요."
        ],
        "err_generic": [
            "en": "Something went wrong. Please try again.",
            "fa": "مشکلی پیش آمد. لطفاً دوباره تلاش کنید.",
            "ar": "حدث خطأ ما. يرجى المحاولة مرة أخرى.",
            "tr": "Bir sorun oluştu. Lütfen tekrar deneyin.",
            "ru": "Что-то пошло не так. Повторите попытку.",
            "de": "Etwas ist schiefgelaufen. Bitte erneut versuchen.",
            "fr": "Une erreur est survenue. Veuillez réessayer.",
            "es": "Algo salió mal. Inténtalo de nuevo.",
            "zh": "出错了，请重试。",
            "ja": "エラーが発生しました。もう一度お試しください。",
            "ko": "문제가 발생했습니다. 다시 시도해 주세요."
        ],
        "thinking_done_chat": [
            "en": "Thought it through", "fa": "بررسی و جمع‌بندی شد", "ar": "تم التحليل", "tr": "Düşünüldü",
            "ru": "Продумано", "de": "Durchdacht", "fr": "Réflexion terminée", "es": "Analizado",
            "zh": "已完成思考", "ja": "思考完了", "ko": "사고 완료"
        ],
        "thinking_done_do": [
            "en": "Completed steps", "fa": "مراحل کار انجام شد", "ar": "تم تنفيذ الخطوات", "tr": "Adımlar tamamlandı",
            "ru": "Шаги выполнены", "de": "Schritte abgeschlossen", "fr": "Étapes terminées", "es": "Pasos completados",
            "zh": "步骤已完成", "ja": "ステップ完了", "ko": "단계 완료"
        ],
        "sec_pinned": [
            "en": "Pinned", "fa": "پین‌شده", "ar": "المثبتة", "tr": "Sabitlenen", "ru": "Закреплено",
            "de": "Angeheftet", "fr": "Épinglés", "es": "Fijados", "zh": "已置顶", "ja": "ピン留め", "ko": "고정됨"
        ],
        "sec_today": [
            "en": "Today", "fa": "امروز", "ar": "اليوم", "tr": "Bugün", "ru": "Сегодня",
            "de": "Heute", "fr": "Aujourd'hui", "es": "Hoy", "zh": "今天", "ja": "今日", "ko": "오늘"
        ],
        "sec_yesterday": [
            "en": "Yesterday", "fa": "دیروز", "ar": "أمس", "tr": "Dün", "ru": "Вчера",
            "de": "Gestern", "fr": "Hier", "es": "Ayer", "zh": "昨天", "ja": "昨日", "ko": "어제"
        ],
        "sec_week": [
            "en": "This Week", "fa": "این هفته", "ar": "هذا الأسبوع", "tr": "Bu Hafta", "ru": "На этой неделе",
            "de": "Diese Woche", "fr": "Cette semaine", "es": "Esta semana", "zh": "本周", "ja": "今週", "ko": "이번 주"
        ],
        "sec_month": [
            "en": "This Month", "fa": "این ماه", "ar": "هذا الشهر", "tr": "Bu Ay", "ru": "В этом месяце",
            "de": "Diesen Monat", "fr": "Ce mois-ci", "es": "Este mes", "zh": "本月", "ja": "今月", "ko": "이번 달"
        ],
        "sec_earlier": [
            "en": "Earlier", "fa": "قدیمی‌تر", "ar": "سابقاً", "tr": "Daha Önce", "ru": "Ранее",
            "de": "Früher", "fr": "Plus tôt", "es": "Antes", "zh": "更早", "ja": "それ以前", "ko": "이전"
        ],
    ]

    static func thinkingStages(isDo: Bool) -> [String] {
        if isDo {
            switch langCode {
            case "fa": return ["Jeff در حال انجام کار", "برنامه‌ریزی مراحل اجرا", "اجرای ابزارهای فضای کاری", "بررسی نهایی نتیجه"]
            case "ar": return ["Jeff يعمل على المهمة", "تخطيط الخطوات", "تشغيل الأدوات", "التحقق من النتيجة"]
            case "tr": return ["Jeff çalışıyor", "Adımlar planlanıyor", "Araçlar çalıştırılıyor", "Sonuç doğrulanıyor"]
            case "ru": return ["Jeff выполняет задачу", "Планирование шагов", "Запуск инструментов", "Проверка результата"]
            case "de": return ["Jeff arbeitet", "Schritte werden geplant", "Tools laufen", "Ergebnis wird geprüft"]
            case "fr": return ["Jeff travaille", "Planification des étapes", "Exécution des outils", "Vérification du résultat"]
            case "es": return ["Jeff está trabajando", "Planificando pasos", "Ejecutando herramientas", "Verificando resultado"]
            case "zh": return ["Jeff 正在执行任务", "规划执行步骤", "调用工作区工具", "校验最终结果"]
            case "ja": return ["Jeffが作業中です", "手順を計画中", "ツールを実行中", "結果を確認中"]
            case "ko": return ["Jeff가 작업 중입니다", "단계 계획 중", "도구 실행 중", "결과 확인 중"]
            default: return ["Jeff is working", "Planning next steps", "Running workspace tools", "Verifying the result"]
            }
        }
        switch langCode {
        case "fa": return ["Jeff در حال فکر کردن", "تحلیل دقیق درخواست", "چیدن ساختار پاسخ", "نهایی‌سازی پاسخ"]
        case "ar": return ["Jeff يفكر", "تحليل سؤالك", "ترتيب الإجابة", "صياغة الرد النهائي"]
        case "tr": return ["Jeff düşünüyor", "Sorunuz analiz ediliyor", "Yanıt yapılandırılıyor", "Son rötuşlar yapılıyor"]
        case "ru": return ["Jeff думает", "Анализ запроса", "Структурирование ответа", "Финальная проверка"]
        case "de": return ["Jeff denkt nach", "Frage wird analysiert", "Antwort wird strukturiert", "Feinschliff"]
        case "fr": return ["Jeff réfléchit", "Analyse de votre question", "Structuration de la réponse", "Finalisation"]
        case "es": return ["Jeff está pensando", "Analizando tu pregunta", "Estructurando la respuesta", "Puliendo la respuesta"]
        case "zh": return ["Jeff 正在思考", "分析你的问题", "整理回答思路", "润色最终回复"]
        case "ja": return ["Jeffが考えています", "質問を分析中", "回答を組み立て中", "仕上げ中"]
        case "ko": return ["Jeff가 생각 중입니다", "질문 분석 중", "답변 구성 중", "마무리 중"]
        default: return ["Jeff is thinking", "Analyzing your question", "Structuring the answer", "Polishing the reply"]
        }
    }

    static func localizedSectionLabel(_ raw: String) -> String {
        switch raw {
        case "Pinned": return t("sec_pinned")
        case "Today": return t("sec_today")
        case "Yesterday": return t("sec_yesterday")
        case "This Week": return t("sec_week")
        case "This Month": return t("sec_month")
        case "Earlier": return t("sec_earlier")
        default: return raw
        }
    }
}

enum JeffModelMeta {
    static func canonicalId(for raw: String) -> String {
        let leaf = (raw.split(separator: "/").last.map(String.init) ?? raw)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if leaf.contains("ultra") { return "jeff-4.0-ultra" }
        if leaf.contains("max") { return "jeff-4.0-max" }
        if leaf.contains("thund") { return "jeff-4.0-thund" }
        return "jeff-4.0-lite"
    }

    static func navLabel(for raw: String) -> String {
        switch canonicalId(for: raw) {
        case "jeff-4.0-ultra": return "4.0 Ultra"
        case "jeff-4.0-max": return "4.0 Max"
        case "jeff-4.0-thund": return "4.0 Thund"
        default: return "4.0 Lite"
        }
    }
    static func rank(for modelId: String) -> Int {
        let mk = modelId.lowercased()
        if mk.contains("lite") { return 0 }
        if mk.contains("thund") { return 1 }
        if mk.contains("max") { return 2 }
        if mk.contains("ultra") { return 3 }
        return 10
    }

    static func displayName(for modelId: String, fallback: String = "") -> String {
        let _ = fallback
        let mk = modelId.lowercased()
        if mk.contains("lite") { return "Jeff 4.0 Lite" }
        if mk.contains("thund") { return "Jeff 4.0 Thund" }
        if mk.contains("max") { return "Jeff 4.0 Max" }
        if mk.contains("ultra") { return "Jeff 4.0 Ultra" }
        return fallback.isEmpty ? modelId : fallback
    }

    static func badge(for modelId: String) -> String {
        let mk = modelId.lowercased()
        if mk.contains("lite") {
            return JeffI18n.pick(en: "Light", fa: "سبک", ar: "خفيف", tr: "Hafif", ru: "Лёгкий", de: "Leicht", fr: "Léger", es: "Ligero", zh: "轻量", ja: "軽量", ko: "라이트")
        }
        if mk.contains("thund") {
            return JeffI18n.pick(en: "Balanced", fa: "متعادل", ar: "متوازن", tr: "Dengeli", ru: "Баланс", de: "Ausgewogen", fr: "Équilibré", es: "Equilibrado", zh: "均衡", ja: "標準", ko: "균형")
        }
        if mk.contains("max") {
            return JeffI18n.pick(en: "Heavy", fa: "قوی", ar: "قوي", tr: "Güçlü", ru: "Мощный", de: "Stark", fr: "Puissant", es: "Potente", zh: "强力", ja: "高性能", ko: "고성능")
        }
        if mk.contains("ultra") {
            return JeffI18n.pick(en: "Flagship", fa: "پرچمدار", ar: "الأقوى", tr: "Amiral", ru: "Флагман", de: "Flaggschiff", fr: "Phare", es: "Insignia", zh: "旗舰", ja: "最上位", ko: "플래그십")
        }
        return ""
    }

    static func subtitle(for modelId: String) -> String {
        let mk = modelId.lowercased()
        if mk.contains("lite") {
            return JeffI18n.pick(
                en: "Fast & light — quick everyday replies",
                fa: "سبک و سریع — مناسب گفتگوهای روزمره",
                ar: "سريع وخفيف — للردود اليومية السريعة",
                tr: "Hızlı ve hafif — günlük yanıtlar için ideal",
                ru: "Лёгкий и быстрый — для ежедневных вопросов",
                de: "Schnell & leicht — ideal für Alltagsfragen",
                fr: "Rapide et léger — réponses du quotidien",
                es: "Rápido y ligero — ideal para el día a día",
                zh: "轻量高速 — 适合日常快速问答",
                ja: "軽量・高速 — 日常の質問に最適",
                ko: "가볍고 빠름 — 일상 대화에 최적"
            )
        }
        if mk.contains("thund") {
            return JeffI18n.pick(
                en: "Smart & agile — balanced speed and quality",
                fa: "چابک و متعادل — تعادل عالی سرعت و هوش",
                ar: "ذكي وسريع — توازن ممتاز بين السرعة والجودة",
                tr: "Akıllı ve çevik — dengeli hız ve kalite",
                ru: "Умный и шустрый — баланс скорости и качества",
                de: "Smart & agil — Tempo trifft Qualität",
                fr: "Agile et précis — équilibre vitesse/qualité",
                es: "Ágil e inteligente — equilibrio ideal",
                zh: "敏捷均衡 — 兼顾速度与智能质量",
                ja: "俊敏で高精度 — 速度と質のバランス",
                ko: "민첩하고 균형잡힘 — 속도와 품질의 조화"
            )
        }
        if mk.contains("max") {
            return JeffI18n.pick(
                en: "Deep & strong — coding, analysis & long docs",
                fa: "سنگین و دقیق — کدنویسی، تحلیل و اسناد حجیم",
                ar: "قوي ودقيق — للبرمجة والتحليل والملفات الطويلة",
                tr: "Derin ve güçlü — kodlama, analiz ve belgeler",
                ru: "Мощный и точный — код, анализ и длинные документы",
                de: "Tief & stark — Coding, Analyse & lange Docs",
                fr: "Approfondi — code, analyse et longs documents",
                es: "Potente — código, análisis y documentos largos",
                zh: "深度强力 — 编程、分析与长文档处理",
                ja: "重厚・高精度 — 開発・分析・長文向け",
                ko: "강력한 분석 — 코딩, 분석 및 긴 문서 처리"
            )
        }
        if mk.contains("ultra") {
            return JeffI18n.pick(
                en: "Maximum power — complex tasks & deep reasoning",
                fa: "حداکثر قدرت — پروژه‌های پیچیده و استدلال عمیق",
                ar: "أقصى قوة — للمهام المعقدة والاستدلال العميق",
                tr: "Maksimum güç — karmaşık görevler ve derin akıl yürütme",
                ru: "Максимум мощности — сложные проекты и рассуждения",
                de: "Maximale Power — komplexe Aufgaben & Reasoning",
                fr: "Puissance maximale — tâches complexes & raisonnement",
                es: "Máxima potencia — tareas complejas y razonamiento",
                zh: "最强旗舰 — 复杂多步任务与深度推理",
                ja: "最大性能 — 複雑なタスクと深い推論",
                ko: "최고 성능 — 복잡한 작업과 깊은 추론"
            )
        }
        return ""
    }

    static func symbol(for modelId: String) -> String {
        let mk = modelId.lowercased()
        if mk.contains("lite") { return "bolt.fill" }
        if mk.contains("thund") { return "sparkles" }
        if mk.contains("max") { return "cpu.fill" }
        if mk.contains("ultra") { return "crown.fill" }
        return "circle.fill"
    }

    static func tint(for modelId: String) -> Color {
        return .primary
    }
}

enum JeffErrorKind {
    case planLimit
    case insufficientQuota
    case fileTooLarge
    case unsupportedMedia
    case rateLimit
    case storageFull
    case network
    case auth
    case server
    case generic
}

struct JeffErrorInfo {
    let kind: JeffErrorKind
    let title: String
    let message: String
    let copyText: String
    let statusCode: Int?
    let errorCode: String?
}

enum JeffErrorPresenter {
    private static let tagRegex = try? NSRegularExpression(pattern: "\\[\\[JERR:(\\d*)\\|([A-Za-z0-9_.\\-]*)\\]\\]")
    private static let timeRegex = try? NSRegularExpression(pattern: "([0-9۰-۹٠-٩]{1,2}:[0-9۰-۹٠-٩]{2})")
    private static let httpPrefixRegex = try? NSRegularExpression(pattern: "^HTTP\\s+\\d{3}\\s*:\\s*", options: [.caseInsensitive])
    private static let wrapperPrefixRegex = try? NSRegularExpression(pattern: "^(Invalid API key|Unknown error)\\s*:\\s*", options: [.caseInsensitive])

    private static let boilerplateLower: Set<String> = [
        "unauthorized", "invalid api key", "invalid_api_key", "authentication failed",
        "insufficient quota", "insufficient_quota", "insufficient credit", "payment required",
        "upgrade required", "upgrade_required", "plan restricted", "plan_restricted", "forbidden",
        "file too large", "file_too_large", "payload too large", "context_length_exceeded",
        "unsupported media type", "unsupported_media_type", "unsupported file format",
        "rate limit exceeded", "rate_limit_exceeded", "too many requests", "rate limited",
        "storage full", "storage_full", "insufficient storage",
        "model unavailable", "model_unavailable", "upstream error", "upstream_error",
        "bad gateway", "service unavailable", "internal server error",
        "server error", "error", "unknown error", "response.failed with no error detail",
    ]

    static func encode(status: Int?, code: String?, message: String) -> String {
        let clean = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let sc = (status ?? 0) > 0 ? String(status!) : ""
        let rawCode = (code ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let ec = rawCode.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" || $0 == ".") }
        if sc.isEmpty && ec.isEmpty { return clean }
        return "[[JERR:\(sc)|\(ec)]]\(clean)"
    }

    static func inferStatus(fromCode code: String?) -> Int? {
        switch (code ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "invalid_api_key", "unauthorized", "session_expired": return 401
        case "insufficient_quota", "payment_required": return 402
        case "upgrade_required", "plan_restricted": return 403
        case "file_too_large", "context_length_exceeded", "payload_too_large": return 413
        case "unsupported_media_type": return 415
        case "rate_limit_exceeded", "too_many_requests": return 429
        case "storage_full", "insufficient_storage": return 507
        case "model_unavailable", "upstream_error", "service_unavailable", "bad_gateway": return 503
        default: return nil
        }
    }

    static func stripTags(_ raw: String) -> String {
        guard let rx = tagRegex else { return raw }
        let range = NSRange(raw.startIndex..., in: raw)
        return rx.stringByReplacingMatches(in: raw, range: range, withTemplate: "")
    }

    static func cleanMessage(_ raw: String?) -> String {
        let stripped = stripTags(raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let wx = wrapperPrefixRegex else { return stripped }
        let range = NSRange(stripped.startIndex..., in: stripped)
        return wx.stringByReplacingMatches(in: stripped, range: range, withTemplate: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func hasArabicScript(_ s: String) -> Bool {
        s.unicodeScalars.contains { $0.value >= 0x0600 && $0.value <= 0x06FF }
    }

    private static func toAsciiDigits(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for sc in s.unicodeScalars {
            let v = sc.value
            if v >= 0x06F0 && v <= 0x06F9, let ch = UnicodeScalar(48 + (v - 0x06F0)) {
                out.append(Character(ch))
            } else if v >= 0x0660 && v <= 0x0669, let ch = UnicodeScalar(48 + (v - 0x0660)) {
                out.append(Character(ch))
            } else {
                out.append(Character(sc))
            }
        }
        return out
    }

    private static func isJunkOrHtml(_ msg: String) -> Bool {
        let clean = msg.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return true }
        let l = clean.lowercased()
        if l.hasPrefix("<!doctype") || l.hasPrefix("<html") || l.contains("<html") || l.contains("</body>") { return true }
        if l.hasPrefix("{") && l.hasSuffix("}") { return true }
        if let hx = httpPrefixRegex, hx.firstMatch(in: clean, range: NSRange(clean.startIndex..., in: clean)) != nil {
            return true
        }
        return false
    }

    static func addCreditsLabel() -> String {
        JeffI18n.pick(en: "Add Credits", fa: "افزایش اعتبار و شارژ", ar: "شحن الرصيد", tr: "Bakiye Yükle", ru: "Пополнить баланс", de: "Guthaben aufladen", fr: "Recharger", es: "Recargar saldo", zh: "充值余额", ja: "チャージする", ko: "크레딧 충전")
    }

    static func signInAgainLabel() -> String {
        JeffI18n.pick(en: "Sign In Again", fa: "ورود مجدد", ar: "تسجيل الدخول مجدداً", tr: "Tekrar Giriş Yap", ru: "Войти снова", de: "Erneut anmelden", fr: "Se reconnecter", es: "Iniciar sesión", zh: "重新登录", ja: "再ログイン", ko: "다시 로그인")
    }

    static func fallbackMessage(for kind: JeffErrorKind) -> String {
        switch kind {
        case .planLimit:
            return JeffI18n.pick(
                en: "This feature isn't included in your current plan. Upgrade to continue.",
                fa: "این قابلیت در پلن فعلی شما فعال نیست. برای ادامه، اشتراک خود را ارتقا دهید.",
                ar: "هذه الميزة غير متاحة في خطتك الحالية. قم بالترقية للمتابعة.",
                tr: "Bu özellik mevcut planınızda aktif değil. Devam etmek için planınızı yükseltin.",
                ru: "Эта функция недоступна на вашем тарифе. Улучшите план, чтобы продолжить.",
                de: "Diese Funktion ist in deinem aktuellen Plan nicht enthalten. Bitte upgrade.",
                fr: "Cette fonctionnalité n'est pas incluse dans votre forfait. Mettez à niveau.",
                es: "Esta función no está incluida en tu plan actual. Mejora tu plan para continuar.",
                zh: "当前方案不包含此功能，请升级方案以继续使用。",
                ja: "現在のプランでは利用できません。アップグレードしてください。",
                ko: "현재 요금제에서 사용할 수 없습니다. 업그레이드해 주세요."
            )
        case .insufficientQuota:
            return JeffI18n.pick(
                en: "Your wallet balance is empty. Add credits to keep chatting.",
                fa: "اعتبار کیف پول شما به پایان رسیده است. برای ادامه، کیف پول خود را شارژ کنید.",
                ar: "نفد رصيد محفظتك. اشحن رصيدك للمتابعة.",
                tr: "Cüzdan bakiyeniz tükendi. Devam etmek için bakiye yükleyin.",
                ru: "Средства на балансе закончились. Пополните кошелёк для продолжения.",
                de: "Dein Guthaben ist aufgebraucht. Lade Credits auf, um fortzufahren.",
                fr: "Votre solde est épuisé. Rechargez pour continuer.",
                es: "Tu saldo se ha agotado. Recarga créditos para continuar.",
                zh: "钱包余额不足，请充值后继续使用。",
                ja: "ウォレット残高が不足しています。チャージして続けてください。",
                ko: "지갑 잔액이 부족합니다. 크레딧을 충전하세요."
            )
        case .fileTooLarge:
            return JeffI18n.pick(
                en: "This file or message exceeds your plan's maximum allowed size.",
                fa: "حجم فایل یا پیام ارسالی بیشتر از سقف مجاز پلن شما است.",
                ar: "يتجاوز حجم الملف أو الرسالة الحد المسموح به في خطتك.",
                tr: "Dosya veya mesaj boyutu planınızın izin verdiği sınırı aşıyor.",
                ru: "Размер файла или сообщения превышает лимит вашего тарифа.",
                de: "Datei oder Nachricht überschreitet das Limit deines Plans.",
                fr: "Le fichier ou le message dépasse la taille autorisée.",
                es: "El archivo o mensaje supera el límite permitido por tu plan.",
                zh: "文件或消息大小超出当前方案允许的上限。",
                ja: "ファイルまたはメッセージが上限サイズを超えています。",
                ko: "파일 또는 메시지가 허용된 최대 크기를 초과했습니다."
            )
        case .unsupportedMedia:
            return JeffI18n.pick(
                en: "This file format is not valid or isn't supported.",
                fa: "فرمت فایل ارسالی معتبر نیست یا پشتیبانی نمی‌شود.",
                ar: "صيغة الملف المرسل غير صالحة أو غير مدعومة.",
                tr: "Gönderilen dosya formatı geçersiz veya desteklenmiyor.",
                ru: "Формат файла недействителен или не поддерживается.",
                de: "Dieses Dateiformat ist ungültig oder wird nicht unterstützt.",
                fr: "Ce format de fichier n'est pas valide ou pris en charge.",
                es: "Este formato de archivo no es válido o no es compatible.",
                zh: "不支持此文件格式或文件无效。",
                ja: "このファイル形式は無効かサポートされていません。",
                ko: "지원되지 않거나 올바르지 않은 파일 형식입니다."
            )
        case .storageFull:
            return JeffI18n.pick(
                en: "Server file storage is temporarily busy. Please try again in a few minutes.",
                fa: "سرور موقتاً با ترافیک فایل مواجه است، لطفاً چند دقیقه دیگر تلاش کنید.",
                ar: "خادم الملفات مشغول مؤقتاً، يرجى المحاولة بعد عدة دقائق.",
                tr: "Sunucu dosya alanı geçici olarak yoğun. Lütfen birkaç dakika sonra tekrar deneyin.",
                ru: "Сервер обработки файлов временно перегружен. Повторите через пару минут.",
                de: "Der Dateispeicher ist vorübergehend ausgelastet. Bitte in wenigen Minuten erneut versuchen.",
                fr: "Le serveur de fichiers est temporairement saturé. Réessayez dans quelques minutes.",
                es: "El servidor de archivos está ocupado temporalmente. Inténtalo en unos minutos.",
                zh: "服务器文件空间暂时繁忙，请几分钟后重试。",
                ja: "ファイルサーバーが一時的に混雑しています。数分後にお試しください。",
                ko: "파일 서버가 일시적으로 혼잡합니다. 잠시 후 다시 시도하세요."
            )
        case .rateLimit: return JeffI18n.t("err_rate")
        case .network: return JeffI18n.t("err_network")
        case .auth: return JeffI18n.t("err_auth")
        case .server:
            return JeffI18n.pick(
                en: "The AI service is temporarily unavailable. Please tap Retry to try again.",
                fa: "اختلال موقتی در ارتباط با سرویس هوش مصنوعی رخ داد. لطفاً دوباره تلاش کنید.",
                ar: "خدمة الذكاء الاصطناعي غير متاحة مؤقتاً. يرجى إعادة المحاولة.",
                tr: "Yapay zekâ servisinde geçici bir sorun var. Lütfen tekrar deneyin.",
                ru: "Сервис ИИ временно недоступен. Попробуйте ещё раз.",
                de: "Der KI-Dienst ist vorübergehend nicht erreichbar. Bitte erneut versuchen.",
                fr: "Le service IA est temporairement indisponible. Veuillez réessayer.",
                es: "El servicio de IA no está disponible temporalmente. Reintenta.",
                zh: "AI 服务暂时不可用，请点击重试。",
                ja: "AIサービスが一時的に利用できません。再試行してください。",
                ko: "AI 서비스를 일시적으로 사용할 수 없습니다. 다시 시도하세요."
            )
        case .generic: return JeffI18n.t("err_generic")
        }
    }

    static func title(for kind: JeffErrorKind) -> String {
        switch kind {
        case .planLimit: return JeffI18n.pick(en: "Upgrade Required", fa: "نیاز به ارتقای پلن", ar: "ترقية مطلوبة", tr: "Yükseltme Gerekli", ru: "Нужно улучшить тариф", de: "Upgrade erforderlich", fr: "Mise à niveau requise", es: "Mejora requerida", zh: "需要升级方案", ja: "アップグレードが必要", ko: "업그레이드 필요")
        case .insufficientQuota: return JeffI18n.pick(en: "Insufficient Credits", fa: "اعتبار کیف پول کافی نیست", ar: "الرصيد غير كافٍ", tr: "Yetersiz Bakiye", ru: "Недостаточно средств", de: "Guthaben aufgebraucht", fr: "Solde insuffisant", es: "Crédito insuficiente", zh: "余额不足", ja: "残高不足", ko: "크레딧 부족")
        case .fileTooLarge: return JeffI18n.pick(en: "File or Message Too Large", fa: "حجم فایل یا پیام بیش از حد مجاز", ar: "الحجم أكبر من المسموح", tr: "Boyut Sınırı Aşıldı", ru: "Превышен размер", de: "Datei zu groß", fr: "Fichier trop volumineux", es: "Archivo demasiado grande", zh: "内容过大", ja: "サイズ超過", ko: "용량 초과")
        case .unsupportedMedia: return JeffI18n.pick(en: "Unsupported File Format", fa: "فرمت فایل پشتیبانی نمی‌شود", ar: "صيغة ملف غير مدعومة", tr: "Desteklenmeyen Format", ru: "Неподдерживаемый формат", de: "Nicht unterstütztes Format", fr: "Format non pris en charge", es: "Formato no compatible", zh: "不支持的文件格式", ja: "未対応の形式", ko: "지원되지 않는 형식")
        case .rateLimit: return JeffI18n.pick(en: "Rate Limit Reached", fa: "محدودیت سرعت درخواست", ar: "تم بلوغ حد الطلبات", tr: "İstek Sınırına Ulaşıldı", ru: "Лимит запросов", de: "Anfragelimit erreicht", fr: "Limite de requêtes", es: "Límite alcanzado", zh: "请求频率受限", ja: "レート制限", ko: "요청 한도 초과")
        case .storageFull: return JeffI18n.pick(en: "Storage Temporarily Full", fa: "حافظه سرور موقتاً پر است", ar: "التخزين ممتلئ مؤقتاً", tr: "Depolama Geçici Olarak Dolu", ru: "Хранилище переполнено", de: "Speicher vorübergehend voll", fr: "Stockage saturé", es: "Almacenamiento lleno", zh: "存储空间暂时已满", ja: "サーバー容量混雑", ko: "저장 공간 혼잡")
        case .auth: return JeffI18n.pick(en: "Session Expired", fa: "نشست کاربری منقضی شد", ar: "انتهت الجلسة", tr: "Oturum Süresi Doldu", ru: "Сессия истекла", de: "Sitzung abgelaufen", fr: "Session expirée", es: "Sesión expirada", zh: "登录已过期", ja: "セッション切れ", ko: "세션 만료")
        case .network: return JeffI18n.pick(en: "Connection Issue", fa: "مشکل در اتصال اینترنت", ar: "مشكلة في الاتصال", tr: "Bağlantı Sorunu", ru: "Проблема с сетью", de: "Verbindungsproblem", fr: "Problème de connexion", es: "Problema de conexión", zh: "网络连接问题", ja: "接続エラー", ko: "연결 문제")
        case .server: return JeffI18n.pick(en: "Temporary Service Issue", fa: "اختلال موقت در سرویس", ar: "خلل مؤقت في الخدمة", tr: "Geçici Servis Sorunu", ru: "Временный сбой сервиса", de: "Vorübergehender Fehler", fr: "Problème temporaire", es: "Problema temporal", zh: "服务暂时异常", ja: "一時的なサービス障害", ko: "일시적 서비스 오류")
        case .generic: return JeffI18n.pick(en: "Request Failed", fa: "انجام درخواست ناموفق بود", ar: "تعذر تنفيذ الطلب", tr: "İstek Başarısız", ru: "Ошибка запроса", de: "Anfrage fehlgeschlagen", fr: "Échec de la requête", es: "Error en la solicitud", zh: "请求失败", ja: "リクエスト失敗", ko: "요청 실패")
        }
    }

    private static func pickDisplayBody(serverBody: String, kind: JeffErrorKind) -> String {
        let fallback = fallbackMessage(for: kind)
        if isJunkOrHtml(serverBody) { return fallback }
        let clean = serverBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimPunct = CharacterSet(charactersIn: ".!؟ ")
        let lower = clean.lowercased().trimmingCharacters(in: trimPunct)
        if boilerplateLower.contains(lower) { return fallback }
        let lang = JeffI18n.langCode
        let serverIsFa = hasArabicScript(clean)
        if lang == "fa" || lang == "ar" {
            return clean
        }
        if serverIsFa {
            if kind == .rateLimit, let tx = timeRegex,
               let match = tx.firstMatch(in: clean, range: NSRange(clean.startIndex..., in: clean)),
               let r = Range(match.range(at: 1), in: clean) {
                let t = toAsciiDigits(String(clean[r]))
                return JeffI18n.pick(
                    en: "Rate limit reached. Resets at \(t).",
                    fa: fallback, ar: fallback,
                    tr: "Limite ulaşıldı. Sıfırlama: \(t).",
                    ru: "Лимит исчерпан. Сброс в \(t).",
                    de: "Limit erreicht. Zurückgesetzt um \(t).",
                    fr: "Limite atteinte. Réinitialisation à \(t).",
                    es: "Límite alcanzado. Se restablece a las \(t).",
                    zh: "已达请求上限，将于 \(t) 重置。",
                    ja: "上限に達しました。\(t) にリセットされます。",
                    ko: "한도에 도달했습니다. \(t) 에 초기화됩니다."
                )
            }
            return fallback
        }
        return clean
    }

    static func present(_ raw: String?) -> JeffErrorInfo {
        let original = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var taggedStatus: Int? = nil
        var taggedCode: String? = nil
        if let rx = tagRegex {
            let matches = rx.matches(in: original, range: NSRange(original.startIndex..., in: original))
            if let last = matches.last {
                if let r1 = Range(last.range(at: 1), in: original) {
                    taggedStatus = Int(original[r1])
                }
                if let r2 = Range(last.range(at: 2), in: original) {
                    let s = String(original[r2]).lowercased()
                    if !s.isEmpty { taggedCode = s }
                }
            }
        }
        let status = taggedStatus ?? inferStatus(fromCode: taggedCode)
        let unwrapped = cleanMessage(original)
        let bodyCandidate: String = {
            if unwrapped.contains("\n"), let lastLine = unwrapped.components(separatedBy: "\n").last {
                let tail = lastLine.trimmingCharacters(in: .whitespacesAndNewlines)
                if !tail.isEmpty && !tail.hasPrefix("⚠") { return tail }
            }
            return unwrapped
        }()
        let lower = bodyCandidate.lowercased()

        // 1. Structured server status/code takes absolute priority
        var structuredKind: JeffErrorKind? = nil
        if status == 401 || taggedCode == "invalid_api_key" {
            structuredKind = .auth
        } else if status == 402 || taggedCode == "insufficient_quota" {
            structuredKind = .insufficientQuota
        } else if status == 403 || taggedCode == "upgrade_required" || taggedCode == "plan_restricted" {
            if lower.contains("suspended") || bodyCandidate.contains("مسدود") || lower.contains("banned") {
                structuredKind = .auth
            } else {
                structuredKind = .planLimit
            }
        } else if status == 413 || taggedCode == "file_too_large" || taggedCode == "context_length_exceeded" {
            structuredKind = .fileTooLarge
        } else if status == 415 || taggedCode == "unsupported_media_type" {
            structuredKind = .unsupportedMedia
        } else if status == 429 || taggedCode == "rate_limit_exceeded" {
            structuredKind = .rateLimit
        } else if status == 507 || taggedCode == "storage_full" {
            structuredKind = .storageFull
        } else if let s = status, [500, 502, 503, 504, 529].contains(s) {
            structuredKind = .server
        } else if taggedCode == "model_unavailable" || taggedCode == "upstream_error" {
            structuredKind = .server
        }

        if let kind = structuredKind {
            let display = pickDisplayBody(serverBody: bodyCandidate, kind: kind)
            let copy = isJunkOrHtml(bodyCandidate) ? display : bodyCandidate
            return JeffErrorInfo(kind: kind, title: title(for: kind), message: display, copyText: copy, statusCode: status, errorCode: taggedCode)
        }

        // 2. Heuristic fallback for legacy / untagged errors
        let kind: JeffErrorKind
        if lower.contains("insufficient_quota") || lower.contains("402") || lower.contains("payment required")
            || bodyCandidate.contains("اعتبار") || bodyCandidate.contains("کیف پول") || bodyCandidate.contains("شارژ")
            || (bodyCandidate.contains("موجودی") && (bodyCandidate.contains("کافی") || bodyCandidate.contains("پایان") || bodyCandidate.contains("تمام"))) {
            kind = .insufficientQuota
        } else if lower.contains("upgrade_required") || lower.contains("plan_restricted") || lower.contains("plan limit")
            || lower.contains("403") || bodyCandidate.contains("پلن فعلی") || (bodyCandidate.contains("سقف") && bodyCandidate.contains("سهمیه")) {
            kind = .planLimit
        } else if lower.contains("file_too_large") || lower.contains("413") || lower.contains("context_length_exceeded")
            || bodyCandidate.contains("حجم فایل") || bodyCandidate.contains("سقف مجاز") {
            kind = .fileTooLarge
        } else if lower.contains("unsupported_media_type") || lower.contains("415") || bodyCandidate.contains("فرمت فایل") {
            kind = .unsupportedMedia
        } else if lower.contains("storage_full") || lower.contains("507") || bodyCandidate.contains("ترافیک فایل") {
            kind = .storageFull
        } else if lower.contains("429") || lower.contains("rate limit") || lower.contains("rate_limit") || lower.contains("too many")
            || bodyCandidate.contains("بازنشانی") || bodyCandidate.contains("محدودیت") {
            kind = .rateLimit
        } else if lower.contains("401") || lower.contains("invalid_api_key") || lower.contains("invalid api key")
            || lower.contains("unauthorized") || lower.contains("session expired") || bodyCandidate.contains("منقضی") {
            kind = .auth
        } else if lower.contains("timed out") || lower.contains("timeout") || lower.contains("offline")
            || lower.contains("not connected") || lower.contains("cannot connect") || lower.contains("network")
            || lower.contains("dns") || lower.contains("ssl")
            || bodyCandidate.contains("اینترنت") || bodyCandidate.contains("شبکه") || bodyCandidate.contains("اتصال") {
            kind = .network
        } else if bodyCandidate.contains("مدل الان در دسترس") || bodyCandidate.contains("پاسخی از سمت سرور")
            || lower.contains("500") || lower.contains("502") || lower.contains("503") || lower.contains("504")
            || lower.contains("overloaded") || lower.contains("unavailable") || lower.contains("upstream_error")
            || bodyCandidate.contains("در دسترس نیست") || bodyCandidate.contains("شلوغ") {
            kind = .server
        } else if lower.contains("missing required") || lower.contains("file_write requires") {
            let msg = JeffI18n.pick(
                en: "Report draft was incomplete — tap Retry to continue cleanly.",
                fa: "پیش‌نویس گزارش کامل دریافت نشد — برای ادامه روی تلاش مجدد بزنید."
            )
            return JeffErrorInfo(kind: .generic, title: title(for: .generic), message: msg, copyText: msg, statusCode: status, errorCode: taggedCode)
        } else {
            let msg = (!isJunkOrHtml(bodyCandidate) && bodyCandidate.count >= 4 && bodyCandidate.count <= 420)
                ? pickDisplayBody(serverBody: bodyCandidate, kind: .generic)
                : JeffI18n.t("err_generic")
            let copy = isJunkOrHtml(bodyCandidate) ? msg : bodyCandidate
            return JeffErrorInfo(kind: .generic, title: title(for: .generic), message: msg, copyText: copy, statusCode: status, errorCode: taggedCode)
        }

        let display = (kind == .network) ? JeffI18n.t("err_network") : pickDisplayBody(serverBody: bodyCandidate, kind: kind)
        let copy = isJunkOrHtml(bodyCandidate) ? display : bodyCandidate
        return JeffErrorInfo(kind: kind, title: title(for: kind), message: display, copyText: copy, statusCode: status, errorCode: taggedCode)
    }

    static func classify(_ raw: String?) -> (kind: JeffErrorKind, message: String) {
        let info = present(raw)
        return (info.kind, info.message)
    }
}

struct JeffInlineErrorCard: View {
    let rawError: String
    var autoRetryAttempt: Int = 0
    var autoRetryCountdown: Int = 0
    var onRetry: (() -> Void)? = nil

    var body: some View {
        let info = JeffErrorPresenter.present(rawError)
        let isUpgrade = info.kind == .planLimit
        let isQuota = info.kind == .insufficientQuota
        let isAuth = info.kind == .auth
        let isWarning = info.kind == .rateLimit || info.kind == .fileTooLarge || info.kind == .unsupportedMedia || info.kind == .storageFull
        let accent: Color = {
            if isUpgrade || isQuota || info.kind == .rateLimit {
                return Color(red: 0.96, green: 0.72, blue: 0.36)
            }
            if isWarning { return Color.orange }
            return Color.red
        }()
        let iconName: String = {
            if isUpgrade { return "sparkles.rectangle.stack.fill" }
            if isQuota { return "creditcard.fill" }
            if isAuth { return "lock.circle.fill" }
            if info.kind == .fileTooLarge { return "exclamationmark.circle.fill" }
            if info.kind == .unsupportedMedia { return "exclamationmark.circle.fill" }
            if info.kind == .storageFull { return "externaldrive.fill" }
            if info.kind == .rateLimit { return "clock.fill" }
            return "exclamationmark.triangle.fill"
        }()

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: iconName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(info.message)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(ChatColors.primaryText.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(spacing: 8) {
                if isUpgrade || isQuota {
                    Button {
                        NotificationCenter.default.post(name: .jeffOpenSubscriptionSheet, object: nil)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isQuota ? "creditcard.fill" : "arrow.up.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text(isQuota ? JeffErrorPresenter.addCreditsLabel() : JeffI18n.t("upgrade"))
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(Color(red: 0x0B/255, green: 0x12/255, blue: 0x1A/255))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if isAuth {
                    Button {
                        Task { @MainActor in
                            JeffLabAuthManager.shared.handleSessionExpired(reason: info.message)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text(JeffErrorPresenter.signInAgainLabel())
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if autoRetryAttempt > 0 && !isAuth {
                    Text("\(JeffI18n.t("retry")) \(autoRetryCountdown)s (\(autoRetryAttempt)/\(AIChatViewModel.retryDelays.count))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.14), in: Capsule())
                } else if let onRetry, !isAuth {
                    Button(action: onRetry) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                            Text(JeffI18n.t("retry"))
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(ChatColors.primaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.30), lineWidth: 1))
        .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
        .contextMenu {
            Button {
                UIPasteboard.general.string = info.copyText
            } label: {
                Label(AppLocalized("Copy Error"), systemImage: "doc.on.doc")
            }
        }
    }
}

enum JeffL10n {
    static var isPersian: Bool { JeffI18n.isPersian }

    static func t(_ en: String, fa: String) -> String { JeffI18n.pick(en: en, fa: fa) }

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
        if msg.isEmpty { return JeffI18n.t("err_generic") }
        let lower = msg.lowercased()
        if msg.contains("فاصله") || lower.contains("space") { return JeffI18n.pick(en: "Password cannot contain spaces.", fa: "رمز عبور نباید فاصله داشته باشد.") }
        if msg.contains("کیبورد") || msg.contains("ایموجی") { return JeffI18n.pick(en: "Use English letters, numbers, and symbols only.", fa: "لطفاً فقط از حروف و اعداد انگلیسی استفاده کنید.") }
        if msg.contains("کد") && (msg.contains("نادرست") || msg.contains("اشتباه") || msg.contains("منقضی") || msg.contains("نامعتبر")) { return JeffI18n.pick(en: "Invalid or expired verification code.", fa: "کد تأیید نامعتبر یا منقضی شده است.") }
        if (msg.contains("رمز") || msg.contains("گذرواژه")) && (msg.contains("نادرست") || msg.contains("اشتباه") || msg.contains("نامعتبر") || msg.contains("صحیح نیست")) { return JeffI18n.pick(en: "Incorrect email or password.", fa: "ایمیل یا رمز عبور اشتباه است.") }
        if msg.contains("ایمیل") && (msg.contains("تکراری") || msg.contains("ثبت") || msg.contains("وجود")) { return JeffI18n.pick(en: "This email is already registered.", fa: "این ایمیل قبلاً ثبت شده است.") }
        if msg.contains("یافت") || msg.contains("پیدا") { return JeffI18n.pick(en: "Account not found.", fa: "حساب کاربری یافت نشد.") }
        if msg.contains("مسدود") || msg.contains("بن") { return JeffI18n.pick(en: "Your account has been suspended.", fa: "حساب کاربری شما مسدود شده است.") }
        return JeffErrorPresenter.classify(msg).message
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
        case .timeout: return "clock.fill"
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

// MARK: - Jeff 4.0 Persistent Local Media Cache (ignores ?exp= so media stays offline forever)
enum JeffMediaKind {
    case image, audio, video
}

enum JeffMediaDiskCache {
    static let audioExts: Set<String> = ["mp3", "wav", "m4a", "aac", "ogg", "flac", "opus", "caf"]
    static let videoExts: Set<String> = ["mp4", "mov", "m4v", "webm", "mkv", "avi"]

    static func mimeToAudioExt(_ mime: String?) -> String? {
        guard let rawMime = mime?.split(separator: ";").first else { return nil }
        let m = rawMime.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if m.contains("mpeg") || m.contains("mp3") { return "mp3" }
        if m.contains("wav") || m.contains("wave") { return "wav" }
        if m.contains("mp4") || m.contains("m4a") { return "m4a" }
        if m.contains("aac") { return "aac" }
        if m.contains("opus") { return "opus" }
        if m.contains("ogg") { return "ogg" }
        if m.contains("flac") { return "flac" }
        if m.contains("caf") { return "caf" }
        return nil
    }

    static func cleanExtension(for raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let low = trimmed.lowercased()
        if low.hasPrefix("data:audio/") {
            let afterData = String(low.dropFirst(5))
            let mime = afterData.split(separator: ";", maxSplits: 1).first
                .flatMap { $0.split(separator: ",", maxSplits: 1).first }
                .map(String.init)
            return mimeToAudioExt(mime) ?? "mp3"
        }
        let noQuery = trimmed.split(separator: "?", maxSplits: 1).first.map(String.init) ?? trimmed
        let noFrag = noQuery.split(separator: "#", maxSplits: 1).first.map(String.init) ?? noQuery
        let pathExt = (URL(string: noFrag)?.pathExtension ?? (noFrag as NSString).pathExtension).lowercased()
        if !pathExt.isEmpty && pathExt.count <= 6 {
            return pathExt
        }
        if let u = URL(string: trimmed),
           let comps = URLComponents(url: u, resolvingAgainstBaseURL: false),
           let qVal = comps.queryItems?.first(where: { ["format", "ext", "type"].contains($0.name.lowercased()) })?.value?.lowercased(),
           !qVal.isEmpty, qVal.count <= 6 {
            return qVal
        }
        return ""
    }

    static func mediaKind(for raw: String) -> JeffMediaKind {
        let ext = cleanExtension(for: raw)
        if raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("data:audio/") || audioExts.contains(ext) {
            return .audio
        }
        if videoExts.contains(ext) { return .video }
        return .image
    }

    static func isAudioCandidate(source: String, alt: String) -> Bool {
        if mediaKind(for: source) == .audio { return true }
        let lowSrc = source.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let ext = cleanExtension(for: source)
        if videoExts.contains(ext) || ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg"].contains(ext) {
            return false
        }
        let lowAlt = alt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let altHints: Set<String> = ["audio", "voice", "tts", "ویس", "صوت", "صدا", "فایل صوتی", "پیام صوتی", "پخش / دانلود صوت", "play / download audio"]
        let isAudioAlt = altHints.contains(lowAlt)
        let isAudioPath = lowSrc.contains("/v1/audio/") || lowSrc.contains("/tts")
        let isFetchable = lowSrc.hasPrefix("http://") || lowSrc.hasPrefix("https://") ||
            lowSrc.hasPrefix("jeff://") || lowSrc.hasPrefix("jefflab://") || lowSrc.hasPrefix("file://")
        return isFetchable && (isAudioAlt || isAudioPath)
    }

    static func stableKey(for raw: String) -> String {
        let base: String
        if raw.lowercased().hasPrefix("data:") {
            base = raw
        } else {
            base = (raw.split(separator: "?", maxSplits: 1).first.map(String.init) ?? raw)
                .split(separator: "#", maxSplits: 1).first.map(String.init) ?? raw
        }
        var h1: UInt64 = 0xcbf29ce484222325
        var h2: UInt64 = 0x84222325cbf29ce4
        for b in base.utf8 {
            h1 ^= UInt64(b); h1 = h1 &* 0x100000001b3
            h2 ^= UInt64(b) &* 31; h2 = h2 &* 0x9e3779b97f4a7c15
        }
        return String(format: "%016llx%016llx", h1, h2)
    }

    static var cacheDir: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = root.appendingPathComponent("JeffMediaCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func fileURL(for raw: String) -> URL {
        let ext = cleanExtension(for: raw)
        let key = stableKey(for: raw)
        if !ext.isEmpty {
            return cacheDir.appendingPathComponent("\(key).\(ext)")
        }
        for candidateExt in audioExts.union(videoExts).union(["jpg", "png"]) {
            let cand = cacheDir.appendingPathComponent("\(key).\(candidateExt)")
            if FileManager.default.fileExists(atPath: cand.path) {
                return cand
            }
        }
        return cacheDir.appendingPathComponent("\(key).bin")
    }

    static func cachedData(for raw: String) -> Data? {
        let url = fileURL(for: raw)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try? Data(contentsOf: url)
    }

    static func save(_ data: Data, for raw: String) {
        guard !data.isEmpty else { return }
        try? data.write(to: fileURL(for: raw), options: .atomic)
    }

    static func looksLikeImage(_ data: Data) -> Bool {
        guard data.count >= 12 else { return false }
        let b = [UInt8](data.prefix(12))
        if b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 { return true } // PNG
        if b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF { return true } // JPEG
        if b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46 { return true } // GIF
        if b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 { return true } // WEBP
        if b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70 { return true } // HEIC/AVIF
        return false
    }

    static func looksLikeTextError(_ data: Data) -> Bool {
        guard !data.isEmpty else { return true }
        let prefix = String(data: data.prefix(64), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if prefix.hasPrefix("<!doctype") || prefix.hasPrefix("<html") || prefix.hasPrefix("<?xml") { return true }
        if prefix.hasPrefix("{") && (prefix.contains("\"error\"") || prefix.contains("\"detail\"") || prefix.contains("\"message\"")) {
            return true
        }
        return false
    }

    static func detectAudioExtension(data: Data, contentType: String?) -> String? {
        if data.count >= 4 {
            let b = [UInt8](data.prefix(16))
            if b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33 { return "mp3" } // ID3
            if b[0] == 0xFF && (b[1] & 0xE0) == 0xE0 { return "mp3" } // MPEG sync
            if b.count >= 12 && b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
                b[8] == 0x57 && b[9] == 0x41 && b[10] == 0x56 && b[11] == 0x45 { return "wav" }
            if b[0] == 0x4F && b[1] == 0x67 && b[2] == 0x67 && b[3] == 0x53 { return "ogg" }
            if b[0] == 0x66 && b[1] == 0x4C && b[2] == 0x61 && b[3] == 0x43 { return "flac" }
            if b[0] == 0x63 && b[1] == 0x61 && b[2] == 0x66 && b[3] == 0x66 { return "caf" }
            if b.count >= 8 && b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70 { return "m4a" }
        }
        return mimeToAudioExt(contentType)
    }

    static func downloadAndCache(url: URL, rawSource: String) async -> URL? {
        let local = fileURL(for: rawSource)
        if FileManager.default.fileExists(atPath: local.path),
           let sz = (try? local.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, sz > 0 {
            return local
        }
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 90
        let sess = URLSession(configuration: cfg)
        for attempt in 0..<2 {
            var req = URLRequest(url: url)
            req.setValue("JeffApp/4.0", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await sess.data(for: req),
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
               !data.isEmpty {
                save(data, for: rawSource)
                return local
            }
            if attempt == 0 {
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }
        return nil
    }

    static func downloadAndCacheAudio(url: URL?, rawSource: String) async -> URL? {
        let trimmed = rawSource.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let existing = fileURL(for: trimmed)
        if FileManager.default.fileExists(atPath: existing.path),
           let sz = (try? existing.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, sz > 0,
           let cached = try? Data(contentsOf: existing), !looksLikeTextError(cached) {
            return existing
        }

        let key = stableKey(for: trimmed)
        if trimmed.lowercased().hasPrefix("data:audio/"),
           let commaIdx = trimmed.firstIndex(of: ",") {
            let header = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: 5)..<commaIdx])
            let mime = header.split(separator: ";").first.map(String.init)
            let b64 = String(trimmed[trimmed.index(after: commaIdx)...])
            guard let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters), !data.isEmpty else {
                return nil
            }
            let ext = detectAudioExtension(data: data, contentType: mime) ?? mimeToAudioExt(mime) ?? "mp3"
            let dst = cacheDir.appendingPathComponent("\(key).\(ext)")
            try? data.write(to: dst, options: .atomic)
            return FileManager.default.fileExists(atPath: dst.path) ? dst : nil
        }

        guard let fetchURL = url ?? URL(string: trimmed) else { return nil }
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 120
        let sess = URLSession(configuration: cfg)
        for attempt in 0..<2 {
            var req = URLRequest(url: fetchURL)
            req.setValue("JeffApp/4.0", forHTTPHeaderField: "User-Agent")
            req.setValue("audio/*, */*", forHTTPHeaderField: "Accept")
            if let (data, resp) = try? await sess.data(for: req),
               let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
               !data.isEmpty, !looksLikeTextError(data) {
                let ct = http.value(forHTTPHeaderField: "Content-Type")
                let urlExt = cleanExtension(for: trimmed)
                let finalExt = audioExts.contains(urlExt) ? urlExt : (detectAudioExtension(data: data, contentType: ct) ?? "mp3")
                let dst = cacheDir.appendingPathComponent("\(key).\(finalExt)")
                try? data.write(to: dst, options: .atomic)
                if FileManager.default.fileExists(atPath: dst.path) {
                    return dst
                }
            }
            if attempt == 0 {
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }
        return nil
    }
}

struct JeffShimmerCard: View {
    var icon: String = "photo"
    var title: String = "Generating..."
    var height: CGFloat = 170
    @State private var phase: CGFloat = -1.0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemGroupedBackground))
            LinearGradient(
                colors: [Color.clear, Color.white.opacity(0.08), Color.clear],
                startPoint: UnitPoint(x: phase - 0.5, y: 0.2),
                endPoint: UnitPoint(x: phase + 0.5, y: 0.8)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.cyan.opacity(0.9))
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(ChatColors.secondaryText)
            }
        }
        .frame(maxWidth: 320)
        .frame(height: height)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.09), lineWidth: 1))
        .onAppear {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                phase = 2.0
            }
        }
    }
}

// MARK: - Jeff 4.0 Deep Research Hover Card + In-App Video/YouTube Link Cards
enum JeffVideoLinkExtractor {
    private static let linkRegex = try? NSRegularExpression(pattern: #"https?://[^\s\)\]>\"']+"#, options: [.caseInsensitive])

    static func extractVideoURLs(from text: String) -> [URL] {
        guard let linkRegex else { return [] }
        let ns = text as NSString
        let matches = linkRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var out: [URL] = []
        for m in matches {
            let raw = ns.substring(with: m.range).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
            let low = raw.lowercased()
            let cleanPath = low.split(separator: "?").first.map(String.init) ?? low
            let isVideo = low.contains("youtube.com/watch") || low.contains("youtu.be/") || low.contains("youtube.com/shorts/")
                || low.contains("vimeo.com/") || low.contains("aparat.com/v/")
                || cleanPath.hasSuffix(".mp4") || cleanPath.hasSuffix(".mov") || cleanPath.hasSuffix(".webm") || cleanPath.hasSuffix(".m4v")
            if isVideo, !seen.contains(raw), let u = URL(string: raw) {
                seen.insert(raw)
                out.append(u)
            }
        }
        return Array(out.prefix(3))
    }

    static func youtubeEmbedURL(for url: URL) -> URL? {
        let s = url.absoluteString
        let low = s.lowercased()
        var vid: String? = nil
        if low.contains("youtu.be/") {
            vid = url.pathComponents.last
        } else if low.contains("youtube.com/shorts/") {
            vid = url.pathComponents.last
        } else if low.contains("youtube.com/watch"), let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            vid = comps.queryItems?.first(where: { $0.name == "v" })?.value
        }
        guard let vid, !vid.isEmpty, vid != "/" else { return nil }
        return URL(string: "https://www.youtube-nocookie.com/embed/\(vid)?playsinline=1&autoplay=1")
    }
}

struct JeffDeepResearchHoverCard: View {
    @State private var pulse = false
    @State private var stepIdx = 0

    private var steps: [String] {
        switch JeffI18n.langCode {
        case "fa": return ["جستجوی منابع معتبر...", "بررسی و تطبیق داده‌ها...", "نگارش گزارش جامع..."]
        case "ar": return ["البحث في المصادر...", "تحليل البيانات...", "إعداد التقرير الشامل..."]
        default: return ["Searching sources...", "Cross-checking findings...", "Synthesizing full report..."]
        }
    }

    var body: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(Color.cyan.opacity(0.16))
                    .frame(width: 34, height: 34)
                    .scaleEffect(pulse ? 1.12 : 0.94)
                Image(systemName: "globe.americas.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.cyan)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(JeffI18n.pick(en: "Deep Research in Progress", fa: "تحقیق عمیق در حال انجام است"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ChatColors.primaryText)
                Text(steps[stepIdx % steps.count])
                    .font(.system(size: 11.5))
                    .foregroundStyle(.cyan)
                    .id(stepIdx)
                    .transition(.opacity)
            }
            Spacer(minLength: 4)
            ProgressView()
                .controlSize(.small)
                .tint(.cyan)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.3), lineWidth: 1))
        .padding(.top, 6)
        .padding(.bottom, 8)
        .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.3)) { stepIdx = (stepIdx + 1) % max(1, steps.count) }
            }
        }
    }
}

struct JeffVideoLinkCardsView: View {
    let urls: [URL]
    var body: some View {
        VStack(spacing: 8) {
            ForEach(urls, id: \.absoluteString) { u in
                let isYT = u.absoluteString.lowercased().contains("youtu")
                Button {
                    NotificationCenter.default.post(name: .jeffOpenVideoURL, object: u)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(isYT ? Color.red : Color.cyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isYT
                                 ? JeffI18n.pick(en: "Watch Video in App", fa: "پخش ویدیو در برنامه")
                                 : JeffI18n.pick(en: "Play Video", fa: "پخش ویدیو"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(ChatColors.primaryText)
                            Text(u.host ?? u.absoluteString)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.1), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
    }
}



// MARK: - Jeff 4.0 Mandatory Secure Auto-Update Manager & Updates Screen
struct JeffIOSUpdateInfo: Equatable {
    let version: String
    let downloadURL: URL
    let sizeBytes: Int64
    let sizeLabelFa: String
    let sizeLabelEn: String
    let releaseNotes: String
}

@MainActor
final class JeffAutoUpdateManager: ObservableObject {
    static let shared = JeffAutoUpdateManager()
    private static let autoCheckKey = "jeff_auto_update_enabled"
    private static let feedURL = URL(string: "https://jefflab.ir/api/v1/app/releases/latest")!
    private static let websiteURL = URL(string: "https://jefflab.ir/#download")!
    private static let allowedHosts: Set<String> = ["jefflab.ir", "www.jefflab.ir", "api.jefflab.ir"]

    @Published var autoCheckEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoCheckEnabled, forKey: Self.autoCheckKey)
            if autoCheckEnabled { checkForUpdate(force: true, manual: false) }
        }
    }
    @Published private(set) var pendingUpdate: JeffIOSUpdateInfo? = nil
    @Published private(set) var latestVersion: String? = nil
    @Published private(set) var lastStatusMsg: String? = nil
    @Published private(set) var checking: Bool = false
    @Published var dismissedForSession: Bool = false
    private var lastCheckDate: Date = .distantPast

    private init() {
        if UserDefaults.standard.object(forKey: Self.autoCheckKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.autoCheckKey)
        }
        self.autoCheckEnabled = UserDefaults.standard.object(forKey: Self.autoCheckKey) as? Bool ?? true
    }

    static var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.15"
    }

    static func isSafeURL(_ url: URL) -> Bool {
        guard let sch = url.scheme?.lowercased(), sch == "https",
              let host = url.host?.lowercased(), allowedHosts.contains(host) else {
            return false
        }
        return true
    }

    private static func parseParts(_ raw: String) -> [Int]? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        let comps = s.split(separator: ".")
        guard !comps.isEmpty, comps.count <= 4 else { return nil }
        var out: [Int] = []
        for c in comps {
            guard let v = Int(c) else { return nil }
            out.append(v)
        }
        return out
    }

    static func compareVersions(_ a: String, _ b: String) -> Int {
        let pa = parseParts(a) ?? [0]
        let pb = parseParts(b) ?? [0]
        let n = max(pa.count, pb.count)
        for i in 0..<n {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va < vb ? -1 : 1 }
        }
        return 0
    }

    func checkForUpdate(force: Bool = false, manual: Bool = false) {
        if !manual && !autoCheckEnabled { return }
        if checking { return }
        if !force && !manual && Date().timeIntervalSince(lastCheckDate) < 60 && pendingUpdate == nil { return }
        lastCheckDate = Date()
        checking = true
        if manual { lastStatusMsg = nil }
        let curVer = Self.currentVersion
        let isFa = JeffL10n.isPersian

        Task {
            defer { self.checking = false }
            var req = URLRequest(url: Self.feedURL)
            req.httpMethod = "GET"
            req.timeoutInterval = 12
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
            req.setValue("JeffApp-iOS/\(curVer)", forHTTPHeaderField: "User-Agent")
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  (root["ok"] as? Bool) == true,
                  let platforms = root["platforms"] as? [String: Any],
                  let iosObj = platforms["ios"] as? [String: Any] else {
                if manual {
                    self.lastStatusMsg = isFa ? "اتصال به jefflab.ir برقرار نشد." : "Could not reach jefflab.ir."
                }
                return
            }
            let avail = (iosObj["available"] as? Bool) ?? false
            let srvVer = ((iosObj["version"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let urlStr = ((iosObj["url"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !srvVer.isEmpty { self.latestVersion = srvVer }
            guard avail, !srvVer.isEmpty, let dlURL = URL(string: urlStr), Self.isSafeURL(dlURL) else {
                if manual {
                    self.lastStatusMsg = isFa ? "نسخه جدیدی ثبت نشده است." : "No release available right now."
                }
                return
            }
            if Self.compareVersions(srvVer, curVer) > 0 {
                self.dismissedForSession = false
                self.pendingUpdate = JeffIOSUpdateInfo(
                    version: srvVer,
                    downloadURL: dlURL,
                    sizeBytes: (iosObj["size_bytes"] as? NSNumber)?.int64Value ?? 0,
                    sizeLabelFa: (iosObj["size_fa"] as? String) ?? "",
                    sizeLabelEn: (iosObj["size_en"] as? String) ?? "",
                    releaseNotes: ((iosObj["release_notes"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                )
                self.lastStatusMsg = isFa ? "نسخه جدید \(srvVer) آماده است!" : "New version \(srvVer) is available!"
            } else {
                self.pendingUpdate = nil
                if manual {
                    self.lastStatusMsg = isFa ? "برنامه روی آخرین نسخه (\(curVer)) است." : "You're up to date (v\(curVer))."
                }
            }
        }
    }

    func openDownload(_ url: URL) {
        let target = Self.isSafeURL(url) ? url : Self.websiteURL
        UIApplication.shared.open(target)
    }

    func openWebsite() {
        UIApplication.shared.open(Self.websiteURL)
    }
}

struct JeffUpdatesView: View {
    @ObservedObject private var mgr = JeffAutoUpdateManager.shared
    private var isFa: Bool { JeffL10n.isPersian }

    var body: some View {
        Form {
            Section {
                HStack {
                    Text(JeffL10n.t("Current Version", fa: "نسخه فعلی"))
                    Spacer()
                    Text(JeffAutoUpdateManager.currentVersion).foregroundStyle(.secondary)
                }
                if let latest = mgr.latestVersion {
                    HStack {
                        Text(JeffL10n.t("Latest on Server", fa: "آخرین نسخه سرور"))
                        Spacer()
                        Text(latest).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $mgr.autoCheckEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(JeffL10n.t("Auto-Updates", fa: "بررسی خودکار آپدیت"))
                        Text(JeffL10n.t("Check jefflab.ir automatically", fa: "بررسی خودکار نسخه جدید از jefflab.ir"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                if let msg = mgr.lastStatusMsg {
                    Text(msg)
                }
            }

            Section {
                Button {
                    mgr.checkForUpdate(force: true, manual: true)
                } label: {
                    HStack {
                        if mgr.checking { ProgressView().controlSize(.small) }
                        Text(mgr.checking
                             ? JeffL10n.t("Checking...", fa: "در حال بررسی...")
                             : JeffL10n.t("Check for Updates", fa: "بررسی نسخه جدید"))
                    }
                }
                .disabled(mgr.checking)

                if let info = mgr.pendingUpdate {
                    Button {
                        mgr.openDownload(info.downloadURL)
                    } label: {
                        Text(JeffL10n.t("Download v\(info.version)", fa: "دانلود نسخه \(info.version)"))
                            .fontWeight(.semibold)
                    }
                }
                Button {
                    mgr.openWebsite()
                } label: {
                    Text(JeffL10n.t("Open jefflab.ir Downloads", fa: "دانلود از سایت jefflab.ir"))
                }
            }
        }
        .navigationTitle(JeffL10n.t("Updates", fa: "بروزرسانی‌ها"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if mgr.latestVersion == nil { mgr.checkForUpdate(force: true, manual: false) }
        }
    }
}

struct JeffMandatoryUpdateOverlay: View {
    @ObservedObject private var mgr = JeffAutoUpdateManager.shared
    private var isFa: Bool { JeffL10n.isPersian }

    var body: some View {
        if let info = mgr.pendingUpdate, !mgr.dismissedForSession {
            ZStack {
                Color.black.opacity(0.68).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.app.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text(JeffL10n.t("Update Available", fa: "بروزرسانی جدید در دسترس است"))
                            .font(.headline.bold())
                            .foregroundStyle(.primary)
                    }
                    let sz = isFa ? info.sizeLabelFa : info.sizeLabelEn
                    Text(
                        isFa
                            ? "نسخه جدید (\(info.version)) منتشر شده است. برای ادامه استفاده ایمن از برنامه، لطفاً بروزرسانی کنید." + (sz.isEmpty ? "" : "\nحجم فایل: \(sz)")
                            : "Version \(info.version) is now available. Please update to continue using Jeff safely." + (sz.isEmpty ? "" : "\nSize: \(sz)")
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    if !info.releaseNotes.isEmpty {
                        Text(info.releaseNotes)
                            .font(.footnote)
                            .foregroundStyle(.primary)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                    }
                    Button {
                        mgr.openDownload(info.downloadURL)
                    } label: {
                        Text(JeffL10n.t("Download Update (v\(info.version))", fa: "دانلود نسخه \(info.version)"))
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primary, in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(Color(UIColor.systemBackground))
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 10) {
                        Button {
                            mgr.openWebsite()
                        } label: {
                            Text(JeffL10n.t("Open Website", fa: "دانلود از سایت"))
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)

                        Button {
                            mgr.checkForUpdate(force: true, manual: true)
                        } label: {
                            Text(JeffL10n.t("Check Again", fa: "بررسی مجدد"))
                                .font(.footnote.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(22)
                .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.primary.opacity(0.1), lineWidth: 1))
                .padding(.horizontal, 24)
            }
            .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
        }
    }
}

// MARK: - Jeff 4.0 Apple-Style Welcome Onboarding Teaser
enum JeffWelcomeTeaserPrefs {
    private static let key = "jeff_welcome_teaser_completed_v1"
    static var isCompleted: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

struct JeffWelcomeTeaserView: View {
    let onFinished: () -> Void
    @State private var index: Int = 0
    private var isFa: Bool { JeffL10n.isPersian }

    private var slides: [(icon: String, title: String, subtitle: String, desc: String)] {
        if isFa {
            return [
                ("sparkles", "Jeff 4.0", "سلام، به نسل جدید خوش آمدید", "دستیار هوش مصنوعی سریع، یکپارچه و آماده برای کارهای روزمره و پروژه‌های حرفه‌ای."),
                ("globe.americas.fill", "پژوهشگر در جیب شما", "Researcher in your pocket", "جستجوی زنده وب، تحقیق عمیق چندمنبعی و گزارش‌های مستند در چند ثانیه."),
                ("photo.on.rectangle.angled", "ساخت و ویرایش تصویر", "Create & Edit Images", "تصاویر حرفه‌ای بسازید یا عکس‌های خودتان را دقیق ویرایش کنید."),
                ("waveform", "تولید صدا و ویس", "Voice & Audio", "متن‌ها را با صدای طبیعی به پیام صوتی تبدیل کنید و همین‌جا بشنوید."),
                ("bubble.left.and.bubble.right.fill", "حالت‌های Chat و Do", "Direct Chat & Full Agent", "به‌صورت پیش‌فرض در Chat سریع گفتگو کنید و هر زمان خواستید در Do به ابزارهای کامل دسترسی داشته باشید."),
            ]
        }
        return [
            ("sparkles", "Jeff 4.0", "Hello, meet your new workspace", "A fast, unified AI assistant built for everyday answers and serious work."),
            ("globe.americas.fill", "Researcher in your pocket", "Live web & deep research", "Search the live web, run multi-source deep research, and get structured reports fast."),
            ("photo.on.rectangle.angled", "Create & Edit Images", "Visual studio in chat", "Generate crisp visuals from text or refine and edit any photo directly in chat."),
            ("waveform", "Voice & Audio", "Natural speech generation", "Turn ideas and replies into natural audio you can play right inside the conversation."),
            ("bubble.left.and.bubble.right.fill", "Chat & Do Modes", "Speed by default, power on demand", "Start effortlessly in Chat mode, and switch to Do whenever you need full agent tools."),
        ]
    }

    var body: some View {
        let isLast = index >= slides.count - 1
        let slide = slides[index]
        ZStack {
            LinearGradient(
                colors: [Color(UIColor.systemBackground), Color(UIColor.secondarySystemBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    if !isLast {
                        Button {
                            JeffWelcomeTeaserPrefs.isCompleted = true
                            onFinished()
                        } label: {
                            Text(JeffL10n.t("Skip", fa: "رد کردن"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                Spacer()

                VStack(spacing: 18) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                            .frame(width: 84, height: 84)
                        Image(systemName: slide.icon)
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    Text(slide.title)
                        .font(.system(size: index == 0 ? 40 : 28, weight: .bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                    Text(slide.subtitle)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Text(slide.desc)
                        .font(.body)
                        .foregroundStyle(.primary.opacity(0.78))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .id(index)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))

                Spacer()

                HStack(spacing: 7) {
                    ForEach(0..<slides.count, id: \.self) { i in
                        Capsule()
                            .fill(i == index ? Color.primary : Color.primary.opacity(0.22))
                            .frame(width: i == index ? 22 : 7, height: 7)
                    }
                }
                .padding(.bottom, 22)

                Button {
                    if isLast {
                        JeffWelcomeTeaserPrefs.isCompleted = true
                        onFinished()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            index += 1
                        }
                    }
                } label: {
                    Text(isLast
                         ? JeffL10n.t("Continue to Sign In", fa: "ورود به Jeff")
                         : JeffL10n.t("Next", fa: "بعدی"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(Color(UIColor.systemBackground))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
        .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
    }
}

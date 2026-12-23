package ir.jefflab.app.ui.jeff

import android.content.Context
import androidx.compose.ui.draw.alpha
import androidx.compose.runtime.collectAsState
import androidx.compose.material.icons.filled.Lock
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import ir.jefflab.app.R
import ir.jefflab.app.data.model.ModelEntry
import java.util.Locale
import androidx.compose.animation.core.animateFloat
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.border
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.Public
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.IconButton
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.viewinterop.AndroidView

internal fun isPersianLocale(context: Context): Boolean = JeffI18n.isPersian(context)

object JeffI18n {
    fun langCode(context: Context): String {
        val loc = context.resources.configuration.locales[0] ?: Locale.getDefault()
        return loc.language.lowercase(Locale.ROOT)
    }

    fun isPersian(context: Context): Boolean = langCode(context) == "fa"
    fun isRTL(context: Context): Boolean = langCode(context).let { it == "fa" || it == "ar" }

    fun pick(
        context: Context,
        en: String,
        fa: String,
        ar: String? = null,
        tr: String? = null,
        ru: String? = null,
        de: String? = null,
        fr: String? = null,
        es: String? = null,
        zh: String? = null,
        ja: String? = null,
        ko: String? = null,
    ): String = when (langCode(context)) {
        "fa" -> fa
        "ar" -> ar ?: en
        "tr" -> tr ?: en
        "ru" -> ru ?: en
        "de" -> de ?: en
        "fr" -> fr ?: en
        "es" -> es ?: en
        "zh" -> zh ?: en
        "ja" -> ja ?: en
        "ko" -> ko ?: en
        else -> en
    }

    fun t(context: Context, key: String): String = when (key) {
        "subscription" -> pick(context, "Subscription", "اشتراک", "الاشتراك", "Abonelik", "Подписка", "Abonnement", "Abonnement", "Suscripción", "订阅", "サブスクリプション", "구독")
        "subscription_sub" -> pick(context, "Plans, limits & usage analytics", "پلن‌ها، سهمیه و آمار مصرف", "الخطط والحدود والاستخدام", "Planlar, limitler ve kullanım", "Тарифы, лимиты и статистика", "Pläne, Limits & Nutzung", "Forfaits, limites et usage", "Planes, límites y uso", "方案、额度与用量", "プラン・上限・利用状況", "요금제, 한도 및 사용량")
        "account_footer" -> pick(context, "Manage your Jeff Lab account, active plan, and usage analytics.", "مدیریت حساب کاربری Jeff Lab، پلن فعال و آمار مصرف.", "إدارة حساب Jeff Lab واشتراكك النشط وتحليلات الاستخدام.", "Jeff Lab hesabınızı, aktif planınızı ve kullanım istatistiklerinizi yönetin.", "Управление аккаунтом Jeff Lab, тарифом и статистикой.")
        "upgrade" -> pick(context, "Upgrade", "ارتقا", "ترقية", "Yükselt", "Улучшить", "Upgrade", "Mettre à niveau", "Mejorar", "升级", "アップグレード", "업그레이드")
        "current_plan" -> pick(context, "Current Plan", "پلن فعلی", "الخطة الحالية", "Mevcut Plan", "Текущий тариф", "Aktueller Plan", "Forfait actuel", "Plan actual", "当前方案", "現在のプラン", "현재 요금제")
        "plans_tab" -> pick(context, "Plans", "پلن‌ها", "الخطط", "Planlar", "Тарифы", "Pläne", "Forfaits", "Planes", "方案", "プラン", "요금제")
        "usage_tab" -> pick(context, "Usage", "مصرف", "الاستخدام", "Kullanım", "Расход", "Nutzung", "Usage", "Uso", "用量", "利用状況", "사용량")
        "history_tab" -> pick(context, "History", "سوابق", "السجل", "Geçmiş", "История", "Verlauf", "Historique", "Historial", "记录", "履歴", "내역")
        "plan_badge" -> pick(context, "Plan", "اشتراک", "خطة", "Plan", "Тариф", "Plan", "Forfait", "Plan", "订阅", "プラン", "플랜")
        "active" -> pick(context, "Active", "فعال", "نشط", "Aktif", "Активен", "Aktiv", "Actif", "Activo", "生效中", "有効", "활성")
        "available_platforms" -> pick(context, "Available on iOS, Android & Desktop", "در دسترس روی iOS، اندروید و دسکتاپ", "متوفر على iOS و Android وسطح المكتب", "iOS, Android ve Masaüstünde kullanılabilir", "Доступно на iOS, Android и ПК", "Verfügbar für iOS, Android & Desktop", "Disponible sur iOS, Android et bureau", "Disponible en iOS, Android y escritorio", "支持 iOS、Android 与桌面端", "iOS・Android・デスクトップ対応", "iOS, Android 및 데스크톱 지원")
        "choose_model" -> pick(context, "Choose Model", "انتخاب مدل", "اختر النموذج", "Model Seç", "Выбор модели", "Modell wählen", "Choisir un modèle", "Elegir modelo", "选择模型", "モデルを選択", "모델 선택")
        "mode_chat" -> pick(context, "Chat", "چت", "دردشة", "Sohbet", "Чат", "Chat", "Chat", "Chat", "对话", "チャット", "채팅")
        "mode_do" -> pick(context, "Do", "انجام", "تنفيذ", "Yap", "Действие", "Ausführen", "Agir", "Hacer", "执行", "実行", "실행")
        "mode_chat_full" -> pick(context, "Chat Mode", "حالت چت", "وضع الدردشة", "Sohbet Modu", "Режим чата", "Chat-Modus", "Mode Chat", "Modo Chat", "对话模式", "チャットモード", "채팅 모드")
        "mode_do_full" -> pick(context, "Do Mode", "حالت انجام", "وضع التنفيذ", "İşlem Modu", "Режим действий", "Aktionsmodus", "Mode Action", "Modo Acción", "执行模式", "実行モード", "실행 모드")
        "retry" -> pick(context, "Retry", "تلاش مجدد", "إعادة المحاولة", "Tekrar dene", "Повторить", "Erneut", "Réessayer", "Reintentar", "重试", "再試行", "다시 시도")
        "err_limit" -> pick(context, "You've reached your plan limit. Upgrade your plan to continue.", "سقف سهمیه پلن شما به پایان رسیده است. برای ادامه، اشتراک خود را ارتقا دهید.", "لقد وصلت إلى حد خطتك. قم بالترقية للمتابعة.", "Plan limitinize ulaştınız. Devam etmek için planınızı yükseltin.", "Лимит тарифа исчерпан. Улучшите план, чтобы продолжить.", "Planlimit erreicht. Upgrade deinen Plan, um fortzufahren.", "Limite du forfait atteinte. Mettez à niveau pour continuer.", "Alcanzaste el límite de tu plan. Mejora tu plan para continuar.", "已达到当前方案上限，请升级方案以继续使用。", "プランの上限に達しました。続けるにはアップグレードしてください。", "요금제 한도에 도달했습니다. 계속하려면 업그레이드하세요.")
        "err_rate" -> pick(context, "Too many requests right now. Please wait a moment and retry.", "تعداد درخواست‌ها زیاد است. چند لحظه صبر کنید و دوباره امتحان کنید.", "طلبات كثيرة جداً حالياً. انتظر لحظة وأعد المحاولة.", "Şu anda çok fazla istek var. Biraz bekleyip tekrar deneyin.", "Слишком много запросов. Подождите немного и повторите.", "Zu viele Anfragen. Bitte kurz warten.", "Trop de requêtes. Patientez un instant.", "Demasiadas solicitudes. Espera un momento.", "请求过于频繁，请稍后重试。", "リクエストが多すぎます。少し待って再試行してください。", "요청이 너무 많습니다. 잠시 후 다시 시도하세요.")
        "err_network" -> pick(context, "Connection interrupted. Check your internet and try again.", "اتصال اینترنت برقرار نیست یا قطع شد. شبکه را بررسی و دوباره تلاش کنید.", "انقطع الاتصال. تحقق من الإنترنت وأعد المحاولة.", "Bağlantı kesildi. İnternetinizi kontrol edip tekrar deneyin.", "Соединение прервано. Проверьте интернет и повторите.", "Verbindung unterbrochen. Bitte Internet prüfen.", "Connexion interrompue. Vérifiez votre réseau.", "Conexión interrumpida. Revisa tu internet.", "网络连接中断，请检查网络后重试。", "接続が中断されました。ネット環境を確認してください。", "연결이 끊어졌습니다. 인터넷을 확인하세요.")
        "err_auth" -> pick(context, "Your session expired. Please sign in again to continue.", "نشست کاربری شما منقضی شده است. لطفاً دوباره وارد شوید.", "انتهت جلستك. يرجى تسجيل الدخول مرة أخرى.", "Oturumunuz sona erdi. Tekrar giriş yapın.", "Сессия истекла. Войдите снова.", "Sitzung abgelaufen. Bitte erneut anmelden.", "Session expirée. Veuillez vous reconnecter.", "Tu sesión expiró. Vuelve a iniciar sesión.", "登录已过期，请重新登录。", "セッション切れです。再ログインしてください。", "세션이 만료되었습니다. 다시 로그인하세요.")
        "err_server" -> pick(context, "Jeff is temporarily busy. Please try again shortly.", "سرور Jeff موقتاً شلوغ است. چند لحظه دیگر دوباره تلاش کنید.", "خادم Jeff مشغول مؤقتاً. حاول بعد قليل.", "Jeff geçici olarak meşgul. Kısa süre sonra tekrar deneyin.", "Сервер Jeff временно занят. Повторите позже.", "Jeff ist vorübergehend ausgelastet.", "Jeff est temporairement occupé.", "Jeff está ocupado temporalmente.", "Jeff 服务暂时繁忙，请稍后再试。", "Jeffは一時的に混み合っています。", "Jeff 서버가 일시적으로 혼잡합니다.")
        "err_generic" -> pick(context, "Something went wrong. Please try again.", "مشکلی پیش آمد. لطفاً دوباره تلاش کنید.", "حدث خطأ ما. يرجى المحاولة مرة أخرى.", "Bir sorun oluştu. Lütfen tekrar deneyin.", "Что-то пошло не так. Повторите попытку.", "Etwas ist schiefgelaufen. Bitte erneut versuchen.", "Une erreur est survenue. Veuillez réessayer.", "Algo salió mal. Inténtalo de nuevo.", "出错了，请重试。", "エラーが発生しました。もう一度お試しください。", "문제가 발생했습니다. 다시 시도해 주세요.")
        "thinking_done_chat" -> pick(context, "Thought it through", "بررسی و جمع‌بندی شد", "تم التحليل", "Düşünüldü", "Продумано", "Durchdacht", "Réflexion terminée", "Analizado", "已完成思考", "思考完了", "사고 완료")
        "thinking_done_do" -> pick(context, "Completed steps", "مراحل کار انجام شد", "تم تنفيذ الخطوات", "Adımlar tamamlandı", "Шаги выполнены", "Schritte abgeschlossen", "Étapes terminées", "Pasos completados", "步骤已完成", "ステップ完了", "단계 완료")
        else -> key
    }

    fun thinkingStages(context: Context, isDo: Boolean): List<String> = if (isDo) {
        when (langCode(context)) {
            "fa" -> listOf("Jeff در حال انجام کار", "برنامه‌ریزی مراحل اجرا", "اجرای ابزارهای فضای کاری", "بررسی نهایی نتیجه")
            "ar" -> listOf("Jeff يعمل على المهمة", "تخطيط الخطوات", "تشغيل الأدوات", "التحقق من النتيجة")
            "tr" -> listOf("Jeff çalışıyor", "Adımlar planlanıyor", "Araçlar çalıştırılıyor", "Sonuç doğrulanıyor")
            "ru" -> listOf("Jeff выполняет задачу", "Планирование шагов", "Запуск инструментов", "Проверка результата")
            "de" -> listOf("Jeff arbeitet", "Schritte werden geplant", "Tools laufen", "Ergebnis wird geprüft")
            "fr" -> listOf("Jeff travaille", "Planification des étapes", "Exécution des outils", "Vérification")
            "es" -> listOf("Jeff está trabajando", "Planificando pasos", "Ejecutando herramientas", "Verificando")
            "zh" -> listOf("Jeff 正在执行任务", "规划执行步骤", "调用工作区工具", "校验最终结果")
            "ja" -> listOf("Jeffが作業中です", "手順を計画中", "ツールを実行中", "結果を確認中")
            "ko" -> listOf("Jeff가 작업 중입니다", "단계 계획 중", "도구 실행 중", "결과 확인 중")
            else -> listOf("Jeff is working", "Planning next steps", "Running workspace tools", "Verifying the result")
        }
    } else {
        when (langCode(context)) {
            "fa" -> listOf("Jeff در حال فکر کردن", "تحلیل دقیق درخواست", "چیدن ساختار پاسخ", "نهایی‌سازی پاسخ")
            "ar" -> listOf("Jeff يفكر", "تحليل سؤالك", "ترتيب الإجابة", "صياغة الرد النهائي")
            "tr" -> listOf("Jeff düşünüyor", "Sorunuz analiz ediliyor", "Yanıt yapılandırılıyor", "Son rötuşlar")
            "ru" -> listOf("Jeff думает", "Анализ запроса", "Структурирование ответа", "Финальная проверка")
            "de" -> listOf("Jeff denkt nach", "Frage wird analysiert", "Antwort wird strukturiert", "Feinschliff")
            "fr" -> listOf("Jeff réfléchit", "Analyse de votre question", "Structuration", "Finalisation")
            "es" -> listOf("Jeff está pensando", "Analizando tu pregunta", "Estructurando respuesta", "Puliendo respuesta")
            "zh" -> listOf("Jeff 正在思考", "分析你的问题", "整理回答思路", "润色最终回复")
            "ja" -> listOf("Jeffが考えています", "質問を分析中", "回答を組み立て中", "仕上げ中")
            "ko" -> listOf("Jeff가 생각 중입니다", "질문 분석 중", "답변 구성 중", "마무리 중")
            else -> listOf("Jeff is thinking", "Analyzing your question", "Structuring the answer", "Polishing the reply")
        }
    }
}

fun jeffModelRank(modelId: String): Int {
    val mk = modelId.lowercase(Locale.ROOT)
    return when {
        "lite" in mk -> 0
        "thund" in mk -> 1
        "max" in mk -> 2
        "ultra" in mk -> 3
        else -> 10
    }
}

object JeffModelMeta {
    fun canonicalId(raw: String): String {
        val leaf = raw.substringAfterLast('/').trim().lowercase(Locale.ROOT)
        return when {
            "ultra" in leaf -> "jeff-4.0-ultra"
            "max" in leaf -> "jeff-4.0-max"
            "thund" in leaf -> "jeff-4.0-thund"
            else -> "jeff-4.0-lite"
        }
    }

    fun navLabel(raw: String): String = when (canonicalId(raw)) {
        "jeff-4.0-ultra" -> "4.0 Ultra"
        "jeff-4.0-max" -> "4.0 Max"
        "jeff-4.0-thund" -> "4.0 Thund"
        else -> "4.0 Lite"
    }
    fun displayName(modelId: String, fallback: String = ""): String {
        val mk = modelId.lowercase(Locale.ROOT)
        return when {
            "lite" in mk -> "Jeff 4.0 Lite"
            "thund" in mk -> "Jeff 4.0 Thund"
            "max" in mk -> "Jeff 4.0 Max"
            "ultra" in mk -> "Jeff 4.0 Ultra"
            else -> fallback.ifBlank { modelId }
        }
    }

    fun badge(context: Context, modelId: String): String {
        val mk = modelId.lowercase(Locale.ROOT)
        return when {
            "lite" in mk -> JeffI18n.pick(context, "Light", "سبک", "خفيف", "Hafif", "Лёгкий", "Leicht", "Léger", "Ligero", "轻量", "軽量", "라이트")
            "thund" in mk -> JeffI18n.pick(context, "Balanced", "متعادل", "متوازن", "Dengeli", "Баланс", "Ausgewogen", "Équilibré", "Equilibrado", "均衡", "標準", "균형")
            "max" in mk -> JeffI18n.pick(context, "Heavy", "قوی", "قوي", "Güçlü", "Мощный", "Stark", "Puissant", "Potente", "强力", "高性能", "고성능")
            "ultra" in mk -> JeffI18n.pick(context, "Flagship", "پرچمدار", "الأقوى", "Amiral", "Флагман", "Flaggschiff", "Phare", "Insignia", "旗舰", "最上位", "플래그십")
            else -> ""
        }
    }

    fun subtitle(context: Context, modelId: String): String {
        val mk = modelId.lowercase(Locale.ROOT)
        return when {
            "lite" in mk -> JeffI18n.pick(context, "Fast & light — quick everyday replies", "سبک و سریع — مناسب گفتگوهای روزمره", "سريع وخفيف — للردود اليومية", "Hızlı ve hafif — günlük yanıtlar", "Лёгкий и быстрый — для ежедневных вопросов", "Schnell & leicht — Alltagsfragen", "Rapide et léger — quotidien", "Rápido y ligero — uso diario", "轻量高速 — 适合日常快速问答", "軽量・高速 — 日常の質問に最適", "가볍고 빠름 — 일상 대화에 최적")
            "thund" in mk -> JeffI18n.pick(context, "Smart & agile — balanced speed and quality", "چابک و متعادل — تعادل عالی سرعت و هوش", "ذكي وسريع — توازن السرعة والجودة", "Akıllı ve çevik — dengeli hız ve kalite", "Умный и шустрый — баланс скорости и качества", "Smart & agil — Tempo trifft Qualität", "Agile et précis — équilibre idéal", "Ágil e inteligente — equilibrio ideal", "敏捷均衡 — 兼顾速度与质量", "俊敏で高精度 — 速度と質のバランス", "민첩하고 균형잡힘 — 속도와 품질")
            "max" in mk -> JeffI18n.pick(context, "Deep & strong — coding, analysis & long docs", "سنگین و دقیق — کدنویسی، تحلیل و اسناد حجیم", "قوي ودقيق — للبرمجة والتحليل والملفات", "Derin ve güçlü — kodlama ve analiz", "Мощный — код, анализ и документы", "Tief & stark — Coding & Analyse", "Approfondi — code et analyse", "Potente — código y análisis", "深度强力 — 编程、分析与长文档", "重厚・高精度 — 開発・分析・長文向け", "강력한 분석 — 코딩 및 긴 문서")
            "ultra" in mk -> JeffI18n.pick(context, "Maximum power — complex tasks & deep reasoning", "حداکثر قدرت — پروژه‌های پیچیده و استدلال عمیق", "أقصى قوة — للمهام المعقدة والاستدلال", "Maksimum güç — karmaşık görevler", "Максимум мощности — сложные проекты", "Maximale Power — komplexe Aufgaben", "Puissance max — tâches complexes", "Máxima potencia — tareas complejas", "最强旗舰 — 复杂多步任务与深度推理", "最大性能 — 複雑なタスクと推論", "최고 성능 — 복잡한 작업과 추론")
            else -> ""
        }
    }

    fun icon(modelId: String): ImageVector {
        val mk = modelId.lowercase(Locale.ROOT)
        return when {
            "lite" in mk -> Icons.Default.Bolt
            "thund" in mk -> Icons.Default.AutoAwesome
            "max" in mk -> Icons.Default.Memory
            "ultra" in mk -> Icons.Default.WorkspacePremium
            else -> Icons.Default.AutoAwesome
        }
    }

    fun tint(modelId: String): Color = Color(0xFF6B7280)
}

enum class JeffErrorKind { PLAN_LIMIT, RATE_LIMIT, NETWORK, AUTH, SERVER, GENERIC }

object JeffErrorPresenter {
    fun classify(context: Context, raw: String?): Pair<JeffErrorKind, String> {
        val msg = raw?.trim().orEmpty()
        val lower = msg.lowercase(Locale.ROOT)
        return when {
            "402" in lower || "insufficient" in lower || "payment required" in lower || "quota" in lower ||
                "topup" in lower || "top up" in lower || "cap reached" in lower || "plan limit" in lower ||
                "اعتبار" in msg || "کیف پول" in msg || "شارژ" in msg ||
                ("موجودی" in msg && ("کافی" in msg || "پایان" in msg || "تمام" in msg)) ||
                ("سقف" in msg && "سهمیه" in msg) -> JeffErrorKind.PLAN_LIMIT to JeffI18n.t(context, "err_limit")
            "429" in lower || "rate limit" in lower || "too many" in lower || "محدودیت" in msg ->
                JeffErrorKind.RATE_LIMIT to JeffI18n.t(context, "err_rate")
            "401" in lower || "403" in lower || "unauthorized" in lower || "invalid api key" in lower || "منقضی" in msg ->
                JeffErrorKind.AUTH to JeffI18n.t(context, "err_auth")
            "timeout" in lower || "timed out" in lower || "offline" in lower || "network" in lower ||
                "ssl" in lower || "dns" in lower || "اینترنت" in msg || "شبکه" in msg || "اتصال" in msg ->
                JeffErrorKind.NETWORK to JeffI18n.t(context, "err_network")
            "ترافیک" in msg || "سقف" in msg || "محدود" in msg -> JeffErrorKind.RATE_LIMIT to JeffI18n.t(context, "err_rate")
            "مدل الان در دسترس" in msg || "پاسخی از سمت سرور" in msg || "500" in lower || "502" in lower || "503" in lower || "504" in lower ||
                "overloaded" in lower || "unavailable" in lower || "در دسترس نیست" in msg || "شلوغ" in msg ->
                JeffErrorKind.SERVER to JeffI18n.t(context, "err_server")
            "missing required" in lower || "file_write requires" in lower ->
                JeffErrorKind.GENERIC to JeffI18n.pick(
                    context,
                    "Report draft was incomplete — tap Retry to continue cleanly.",
                    "پیش‌نویس گزارش کامل دریافت نشد — برای ادامه روی تلاش مجدد بزنید.",
                )
            else -> JeffErrorKind.GENERIC to JeffI18n.t(context, "err_generic")
        }
    }
}

@Composable
fun JeffModelPopupDialog(
    currentModelId: String,
    entries: List<ModelEntry>,
    onSelect: (ModelEntry) -> Unit,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val sorted = entries.filter { !it.isHidden }.sortedBy { jeffModelRank(it.model.id) }
    val dir = if (JeffI18n.isRTL(context)) LayoutDirection.Rtl else LayoutDirection.Ltr

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        CompositionLocalProvider(LocalLayoutDirection provides dir) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black.copy(alpha = 0.35f))
                    .clickable(onClick = onDismiss)
                    .padding(top = 86.dp, start = 16.dp, end = 16.dp),
                contentAlignment = Alignment.TopCenter,
            ) {
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = MaterialTheme.colorScheme.surfaceContainerHigh,
                    tonalElevation = 8.dp,
                    shadowElevation = 18.dp,
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f)),
                    modifier = Modifier
                        .widthIn(max = 350.dp)
                        .fillMaxWidth()
                        .clickable(enabled = false) {},
                ) {
                    Column(
                        modifier = Modifier.padding(10.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 8.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = JeffI18n.t(context, "choose_model"),
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.weight(1f),
                            )
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .size(26.dp)
                                    .clip(CircleShape)
                                    .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f))
                                    .clickable(onClick = onDismiss),
                            ) {
                                Icon(
                                    Icons.Default.Close,
                                    contentDescription = null,
                                    modifier = Modifier.size(14.dp),
                                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                )
                            }
                        }

                        val authState by ir.jefflab.app.jeff.JeffLabAuthManager.state.collectAsState()
                        val isFa = JeffI18n.isPersian(context)
                        var lockNotice by remember { mutableStateOf<String?>(null) }
                        LaunchedEffect(Unit) {
                            ir.jefflab.app.jeff.JeffLabAuthManager.fetchSubscriptionStatus(context)
                            ir.jefflab.app.jeff.JeffLabAuthManager.fetchPlansCatalog(context, JeffI18n.langCode(context))
                        }

                        if (!lockNotice.isNullOrBlank()) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(bottom = 4.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f))
                                    .padding(horizontal = 10.dp, vertical = 8.dp),
                            ) {
                                Icon(
                                    Icons.Default.Lock,
                                    contentDescription = null,
                                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.size(14.dp),
                                )
                                Text(
                                    text = lockNotice.orEmpty(),
                                    fontSize = 11.5.sp,
                                    color = MaterialTheme.colorScheme.onSurface,
                                )
                            }
                        }

                        val _subKey = authState.subscription?.allowedPacks?.joinToString(",")
                        sorted.forEach { entry ->
                            val mid = entry.model.id
                            val locked = _subKey != null && !ir.jefflab.app.jeff.JeffLabAuthManager.isPackAllowed(mid) ||
                                (_subKey == null && !ir.jefflab.app.jeff.JeffLabAuthManager.isPackAllowed(mid))
                            val active = !locked && (
                                currentModelId.equals(mid, ignoreCase = true) ||
                                    currentModelId.equals(entry.id, ignoreCase = true) ||
                                    currentModelId.equals(entry.model.displayName, ignoreCase = true)
                                )
                            val reqPlan = if (locked) ir.jefflab.app.jeff.JeffLabAuthManager.requiredPlanName(mid, isFa) else null
                            val badge = JeffModelMeta.badge(context, mid)
                            val sub = JeffModelMeta.subtitle(context, mid)
                            val neutralFg = if (locked) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface

                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (active) MaterialTheme.colorScheme.onSurface.copy(alpha = 0.09f) else Color.Transparent)
                                    .alpha(if (locked) 0.72f else 1f)
                                    .clickable {
                                        if (locked) {
                                            lockNotice = if (reqPlan != null) {
                                                if (isFa) "برای استفاده از این مدل، حساب خود را به پلن $reqPlan ارتقا دهید."
                                                else "Upgrade to the $reqPlan plan to unlock this model."
                                            } else {
                                                if (isFa) "این مدل در پلن فعلی شما فعال نیست. برای دسترسی، پلن خود را ارتقا دهید."
                                                else "This model is not included in your current plan. Upgrade to unlock."
                                            }
                                        } else {
                                            onSelect(entry)
                                            onDismiss()
                                        }
                                    }
                                    .padding(horizontal = 10.dp, vertical = 10.dp),
                            ) {
                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .size(36.dp)
                                        .background(
                                            MaterialTheme.colorScheme.onSurface.copy(alpha = if (locked) 0.05f else 0.09f),
                                            RoundedCornerShape(10.dp),
                                        ),
                                ) {
                                    Icon(
                                        if (locked) Icons.Default.Lock else JeffModelMeta.icon(mid),
                                        contentDescription = null,
                                        tint = neutralFg,
                                        modifier = Modifier.size(18.dp),
                                    )
                                }
                                Spacer(Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                    ) {
                                        Text(
                                            text = JeffModelMeta.displayName(mid, entry.model.displayName),
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = neutralFg,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                        if (locked) {
                                            Text(
                                                text = if (isFa) "قفل" else "Locked",
                                                fontSize = 9.5.sp,
                                                fontWeight = FontWeight.SemiBold,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                modifier = Modifier
                                                    .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
                                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                                            )
                                        } else if (badge.isNotBlank()) {
                                            Text(
                                                text = badge,
                                                fontSize = 9.5.sp,
                                                fontWeight = FontWeight.Medium,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                modifier = Modifier
                                                    .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), CircleShape)
                                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                                            )
                                        }
                                    }
                                    if (locked) {
                                        Text(
                                            text = if (reqPlan != null) {
                                                if (isFa) "با ارتقا به پلن $reqPlan قابل استفاده است" else "Requires $reqPlan plan"
                                            } else {
                                                if (isFa) "با ارتقای پلن قابل استفاده است" else "Requires plan upgrade"
                                            },
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Medium,
                                            color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.78f),
                                            maxLines = 1,
                                        )
                                    }
                                    if (sub.isNotBlank()) {
                                        Text(
                                            text = sub,
                                            fontSize = 11.5.sp,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                                            lineHeight = 15.sp,
                                            maxLines = 2,
                                        )
                                    }
                                }
                                if (active) {
                                    Spacer(Modifier.width(8.dp))
                                    Icon(
                                        Icons.Default.CheckCircle,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.onSurface,
                                        modifier = Modifier.size(19.dp),
                                    )
                                } else if (locked) {
                                    Spacer(Modifier.width(8.dp))
                                    Icon(
                                        Icons.Default.Lock,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                                        modifier = Modifier.size(16.dp),
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

internal fun formatJeffValidity(context: Context, raw: String): String {
    val clean = raw.trim()
    if (clean.isEmpty()) return ""
    if (isPersianLocale(context)) return clean
    val ascii = clean.map { ch ->
        when (ch) {
            in '۰'..'۹' -> ('0' + (ch - '۰'))
            in '٠'..'٩' -> ('0' + (ch - '٠'))
            else -> ch
        }
    }.joinToString("")
    return when {
        "نامحدود" in ascii && "ادمین" in ascii -> context.getString(R.string.jeff_validity_unlimited_admin)
        "نامحدود" in ascii || "بدون انقضا" in ascii || "دائمی" in ascii -> context.getString(R.string.jeff_validity_unlimited)
        "سال" in ascii -> Regex("\\d+").find(ascii)?.value?.let { context.getString(R.string.jeff_validity_years, it) }.orEmpty()
        "منقضی" in ascii -> context.getString(R.string.jeff_validity_expired)
        "روز" in ascii -> Regex("\\d+").find(ascii)?.value?.let { context.getString(R.string.jeff_validity_days, it) }.orEmpty()
        "ماه" in ascii -> Regex("\\d+").find(ascii)?.value?.let { context.getString(R.string.jeff_validity_months, it) }.orEmpty()
        ascii.any { it in '\u0600'..'\u06FF' } -> ""
        else -> clean
    }
}

internal fun localizeJeffError(context: Context, raw: String?): String {
    val msg = raw?.trim().orEmpty()
    if (msg.isEmpty()) return JeffI18n.t(context, "err_generic")
    if ("فاصله" in msg || "Space" in msg) return JeffI18n.pick(context, "Password cannot contain spaces.", "رمز عبور نباید فاصله داشته باشد.")
    if ("کیبورد" in msg || "فارسی" in msg || "ایموجی" in msg) return JeffI18n.pick(context, "Use English letters, numbers, and symbols only.", "لطفاً فقط از حروف و اعداد انگلیسی استفاده کنید.")
    if ("کد" in msg && ("نادرست" in msg || "اشتباه" in msg || "منقضی" in msg || "نامعتبر" in msg)) return JeffI18n.pick(context, "Invalid or expired verification code.", "کد تأیید نامعتبر یا منقضی شده است.")
    if (("رمز" in msg || "گذرواژه" in msg) && ("نادرست" in msg || "اشتباه" in msg || "نامعتبر" in msg)) return JeffI18n.pick(context, "Incorrect email or password.", "ایمیل یا رمز عبور اشتباه است.")
    if ("ایمیل" in msg && ("تکراری" in msg || "ثبت" in msg || "وجود" in msg)) return JeffI18n.pick(context, "This email is already registered.", "این ایمیل قبلاً ثبت شده است.")
    if ("یافت" in msg || "پیدا" in msg) return JeffI18n.pick(context, "Account not found.", "حساب کاربری یافت نشد.")
    if ("مسدود" in msg || "بن" in msg) return JeffI18n.pick(context, "Your account has been suspended.", "حساب کاربری شما مسدود شده است.")
    return JeffErrorPresenter.classify(context, msg).second
}

fun isInsufficientCreditError(raw: String?): Boolean {
    val msg = raw?.trim().orEmpty()
    if (msg.isEmpty()) return false
    val lower = msg.lowercase(Locale.ROOT)
    return "insufficient_quota" in lower || "insufficient" in lower || "402" in lower ||
        "payment required" in lower || "quota" in lower || "topup" in lower || "top up" in lower ||
        "cap reached" in lower || "plan limit" in lower || "اعتبار" in msg || "کیف پول" in msg || "شارژ" in msg ||
        ("موجودی" in msg && ("کافی" in msg || "پایان" in msg || "تمام" in msg))
}

internal fun localizeJeffSubPhrase(context: Context, raw: String?): String {
    val s = raw?.trim().orEmpty()
    if (s.isEmpty() || isPersianLocale(context)) return s
    if (s.none { it in '\u0600'..'\u06FF' }) return s
    var out = s.map { ch ->
        when (ch) {
            in '۰'..'۹' -> ('0' + (ch - '۰'))
            in '٠'..'٩' -> ('0' + (ch - '٠'))
            'ي' -> 'ی'
            'ك' -> 'ک'
            else -> ch
        }
    }.joinToString("").replace("\u200C", " ")
    val map = listOf(
        "تولید و ویرایش پیشرفته" to "Advanced creation & editing",
        "تولید و ویرایش گسترده" to "Expanded creation & editing",
        "تولید و ویرایش کامل" to "Full creation & editing",
        "محدودیت موقت" to "Temporarily limited",
        "تولید و ویرایش" to "Creation & editing",
        "بالاترین اولویت" to "Highest priority",
        "اولویت استاندارد" to "Standard priority",
        "اولویت ویژه" to "Priority",
        "اولویت بالا" to "High priority",
        "اولویت عادی" to "Standard priority",
        "در دسترس نیست" to "Not included",
        "حداکثر سرعت" to "Maximum speed",
        "حداکثر کیفیت" to "Maximum quality",
        "بسیار محدود" to "Very limited",
        "بسیار سریع" to "Very fast",
        "محدود موقت" to "Temporarily limited",
        "ویرایش تصویر" to "Image editing",
        "تولید تصویر" to "Image creation",
        "تولید ویدیو" to "Video generation",
        "تولید سبک" to "Light generation",
        "پیشرفته تر" to "Advanced",
        "گسترده تر" to "Expanded",
        "در دسترس" to "Available",
        "فوق سریع" to "Ultra-fast",
        "سریع تر" to "Faster",
        "حداکثری" to "Maximum",
        "استاندارد" to "Standard",
        "اقتصادی" to "Essential",
        "غیرفعال" to "Not included",
        "پیشرفته" to "Advanced",
        "حرفه ای" to "Pro",
        "نامحدود" to "Unlimited",
        "حداکثر" to "Maximum",
        "گسترده" to "Expanded",
        "بالاتر" to "Higher",
        "دقیقه" to "m",
        "محدود" to "Limited",
        "هفتگی" to "weekly",
        "ساعت" to "h",
        "سریع" to "Fast",
        "ویژه" to "Priority",
        "عادی" to "Standard",
        "فعال" to "Active",
        "پایه" to "Basic",
        "بالا" to "High",
        "روز" to "d",
        " و " to " ",
    )
    for ((k, v) in map) out = out.replace(k, v)
    out = out.replace(Regex("\\s+"), " ").trim()
    return if (out.any { it in '\u0600'..'\u06FF' }) {
        out.replace(Regex("[\\u0600-\\u06FF]+"), "").replace(Regex("\\s+"), " ").trim()
    } else out
}

object JeffMediaDiskCache {
    private val audioExts = setOf("mp3", "wav", "m4a", "aac", "ogg", "flac", "opus", "caf")
    private val videoExts = setOf("mp4", "mov", "m4v", "avi", "mkv", "webm")
    private val queryExtRegex = Regex("(?:^|[?&])(?:format|ext|type)=([a-z0-9]{2,6})(?:&|$)", RegexOption.IGNORE_CASE)

    fun mimeToAudioExt(mime: String?): String? {
        val m = mime?.substringBefore(';')?.trim()?.lowercase(Locale.ROOT) ?: return null
        return when {
            "mpeg" in m || "mp3" in m -> "mp3"
            "wav" in m || "wave" in m -> "wav"
            "mp4" in m || "m4a" in m -> "m4a"
            "aac" in m -> "aac"
            "opus" in m -> "opus"
            "ogg" in m -> "ogg"
            "flac" in m -> "flac"
            "caf" in m -> "caf"
            "webm" in m -> "webm"
            else -> null
        }
    }

    fun cleanExtension(raw: String): String {
        val low = raw.trim().lowercase(Locale.ROOT)
        if (low.startsWith("data:audio/")) {
            val mime = low.removePrefix("data:").substringBefore(';').substringBefore(',')
            return mimeToAudioExt(mime) ?: "mp3"
        }
        val clean = raw.substringBefore('?').substringBefore('#')
        val lastSeg = clean.substringAfterLast('/')
        val decoded = runCatching { java.net.URLDecoder.decode(lastSeg, "UTF-8") }.getOrDefault(lastSeg)
        val pathExt = decoded.substringAfterLast('.', "").lowercase(Locale.ROOT)
        if (pathExt.isNotBlank() && pathExt.length <= 6) return pathExt
        val qMatch = queryExtRegex.find(raw.substringBefore('#'))
        return qMatch?.groupValues?.getOrNull(1)?.lowercase(Locale.ROOT) ?: ""
    }

    fun isAudio(raw: String): Boolean {
        val trimmed = raw.trim()
        if (trimmed.startsWith("data:audio/", ignoreCase = true)) return true
        return cleanExtension(trimmed) in audioExts
    }

    fun isVideo(raw: String): Boolean = cleanExtension(raw) in videoExts

    fun isAudioCandidate(alt: String, url: String): Boolean {
        if (isAudio(url)) return true
        val lowUrl = url.trim().lowercase(Locale.ROOT)
        val ext = cleanExtension(url)
        if (ext in videoExts || ext in setOf("png", "jpg", "jpeg", "gif", "webp", "bmp", "svg")) return false
        val lowAlt = alt.trim().lowercase(Locale.ROOT)
        val hasAudioAlt = lowAlt in setOf("audio", "voice", "tts", "ویس", "صوت", "صدا", "فایل صوتی", "پیام صوتی", "پخش / دانلود صوت", "play / download audio")
        val hasAudioPath = "/v1/audio/" in lowUrl || "/tts" in lowUrl
        val isFetchable = lowUrl.startsWith("http://") || lowUrl.startsWith("https://") ||
            lowUrl.startsWith("jeff://") || lowUrl.startsWith("file://") || lowUrl.startsWith("/")
        return isFetchable && (hasAudioAlt || hasAudioPath)
    }

    private fun stableKey(raw: String): String {
        val base = if (raw.startsWith("data:", ignoreCase = true)) raw else raw.substringBefore('?').substringBefore('#')
        var h1 = -3750763034362895579L // 0xcbf29ce484222325
        var h2 = -8925501342670791452L
        for (b in base.toByteArray(Charsets.UTF_8)) {
            val u = b.toLong() and 0xFFL
            h1 = (h1 xor u) * 1099511628211L
            h2 = (h2 xor (u * 31L)) * -7046029254386353131L
        }
        return "%016x%016x".format(h1, h2)
    }

    fun fileFor(context: Context, rawUrl: String): java.io.File {
        val dir = java.io.File(context.filesDir, "jeff_media_cache").apply { mkdirs() }
        val ext = cleanExtension(rawUrl).ifBlank { "bin" }
        return java.io.File(dir, "${stableKey(rawUrl)}.$ext")
    }

    fun cachedFile(context: Context, rawUrl: String): java.io.File? {
        val direct = fileFor(context, rawUrl)
        if (direct.exists() && direct.length() > 0L && !looksLikeTextError(direct)) return direct
        if (cleanExtension(rawUrl).isBlank()) {
            val dir = java.io.File(context.filesDir, "jeff_media_cache")
            val key = stableKey(rawUrl)
            for (ext in audioExts + videoExts) {
                val cand = java.io.File(dir, "$key.$ext")
                if (cand.exists() && cand.length() > 0L && !looksLikeTextError(cand)) return cand
            }
        }
        return null
    }

    fun looksLikeImage(file: java.io.File): Boolean {
        if (!file.exists() || file.length() < 12L) return false
        val b = ByteArray(12)
        val n = runCatching { file.inputStream().use { it.read(b) } }.getOrDefault(0)
        if (n < 12) return false
        val u0 = b[0].toInt() and 0xFF
        val u1 = b[1].toInt() and 0xFF
        val u2 = b[2].toInt() and 0xFF
        val u3 = b[3].toInt() and 0xFF
        if (u0 == 0x89 && u1 == 0x50 && u2 == 0x4E && u3 == 0x47) return true // PNG
        if (u0 == 0xFF && u1 == 0xD8 && u2 == 0xFF) return true // JPEG
        if (u0 == 0x47 && u1 == 0x49 && u2 == 0x46) return true // GIF
        if (u0 == 0x52 && u1 == 0x49 && u2 == 0x46 && u3 == 0x46 && b[8] == 'W'.code.toByte() && b[9] == 'E'.code.toByte()) return true // WEBP
        if (b[4] == 'f'.code.toByte() && b[5] == 't'.code.toByte() && b[6] == 'y'.code.toByte() && b[7] == 'p'.code.toByte()) return true // HEIC/AVIF
        return false
    }

    private fun looksLikeTextError(file: java.io.File): Boolean {
        if (!file.exists() || file.length() == 0L) return true
        val buf = ByteArray(64)
        val n = runCatching { file.inputStream().use { it.read(buf) } }.getOrDefault(0)
        if (n <= 0) return true
        val head = String(buf, 0, n, Charsets.UTF_8).trimStart().lowercase(Locale.ROOT)
        return head.startsWith("<!doctype") || head.startsWith("<html") || head.startsWith("<?xml") ||
            (head.startsWith("{") && ("\"error\"" in head || "\"detail\"" in head || "\"message\"" in head))
    }

    private fun detectAudioExtension(head: ByteArray, n: Int, contentType: String?): String? {
        if (n >= 4) {
            val b0 = head[0].toInt() and 0xFF
            val b1 = head[1].toInt() and 0xFF
            val b2 = head[2].toInt() and 0xFF
            val b3 = head[3].toInt() and 0xFF
            if (b0 == 0x49 && b1 == 0x44 && b2 == 0x33) return "mp3" // ID3
            if (b0 == 0xFF && (b1 and 0xE0) == 0xE0) return "mp3" // MPEG frame sync
            if (b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46 && n >= 12 &&
                head[8] == 'W'.code.toByte() && head[9] == 'A'.code.toByte() &&
                head[10] == 'V'.code.toByte() && head[11] == 'E'.code.toByte()
            ) return "wav"
            if (b0 == 0x4F && b1 == 0x67 && b2 == 0x67 && b3 == 0x53) return "ogg" // OggS
            if (b0 == 0x66 && b1 == 0x4C && b2 == 0x61 && b3 == 0x43) return "flac" // fLaC
            if (b0 == 0x63 && b1 == 0x61 && b2 == 0x66 && b3 == 0x66) return "caf" // caff
            if (n >= 8 && head[4] == 'f'.code.toByte() && head[5] == 't'.code.toByte() &&
                head[6] == 'y'.code.toByte() && head[7] == 'p'.code.toByte()
            ) return "m4a"
        }
        return mimeToAudioExt(contentType)
    }

    private fun moveTmpToDst(tmp: java.io.File, dst: java.io.File): Boolean {
        if (dst.exists()) runCatching { dst.delete() }
        if (tmp.renameTo(dst)) return true
        return runCatching {
            tmp.copyTo(dst, overwrite = true)
            tmp.delete()
            dst.exists() && dst.length() > 0L
        }.getOrDefault(false)
    }

    private fun openConnectionFollowingRedirects(startUrl: String): java.net.HttpURLConnection? {
        var currentUrl = startUrl
        repeat(5) {
            val conn = (java.net.URL(currentUrl).openConnection() as java.net.HttpURLConnection).apply {
                connectTimeout = 20_000
                readTimeout = 60_000
                setRequestProperty("User-Agent", "JeffApp/4.0")
                setRequestProperty("Accept", "*/*")
                instanceFollowRedirects = false
            }
            val code = conn.responseCode
            if (code in 301..308) {
                val loc = conn.getHeaderField("Location")
                conn.disconnect()
                if (loc.isNullOrBlank()) return null
                currentUrl = java.net.URL(java.net.URL(currentUrl), loc).toString()
            } else {
                return conn
            }
        }
        return null
    }

    suspend fun downloadAndCache(context: Context, rawUrl: String): java.io.File? =
        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            cachedFile(context, rawUrl)?.let { return@withContext it }
            val dst = fileFor(context, rawUrl)
            val tmp = java.io.File(dst.parentFile, "${dst.name}.tmp")
            repeat(2) { attempt ->
                runCatching {
                    val conn = openConnectionFollowingRedirects(rawUrl) ?: return@runCatching
                    try {
                        if (conn.responseCode in 200..299) {
                            conn.inputStream.use { input ->
                                tmp.outputStream().use { out -> input.copyTo(out) }
                            }
                            if (tmp.length() > 0L && moveTmpToDst(tmp, dst)) {
                                return@withContext dst
                            }
                        }
                    } finally {
                        conn.disconnect()
                    }
                }
                runCatching { if (tmp.exists()) tmp.delete() }
                if (attempt == 0) kotlinx.coroutines.delay(700L)
            }
            null
        }

    suspend fun downloadAndCacheAudio(context: Context, rawUrl: String): java.io.File? =
        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            val trimmed = rawUrl.trim()
            if (trimmed.isBlank()) return@withContext null
            cachedFile(context, trimmed)?.let { return@withContext it }

            val dir = java.io.File(context.filesDir, "jeff_media_cache").apply { mkdirs() }
            val key = stableKey(trimmed)

            if (trimmed.startsWith("data:audio/", ignoreCase = true)) {
                val comma = trimmed.indexOf(',')
                if (comma <= 0) return@withContext null
                val header = trimmed.substring(5, comma)
                val mime = header.substringBefore(';').trim()
                val payload = trimmed.substring(comma + 1)
                val bytes = runCatching {
                    android.util.Base64.decode(payload, android.util.Base64.DEFAULT)
                }.getOrNull() ?: return@withContext null
                if (bytes.isEmpty()) return@withContext null
                val ext = detectAudioExtension(bytes, minOf(bytes.size, 16), mime) ?: mimeToAudioExt(mime) ?: "mp3"
                val dst = java.io.File(dir, "$key.$ext")
                val tmp = java.io.File(dir, "$key.$ext.tmp")
                return@withContext runCatching {
                    tmp.writeBytes(bytes)
                    if (moveTmpToDst(tmp, dst)) dst else null
                }.getOrNull()
            }

            val tmp = java.io.File(dir, "$key.audio.tmp")
            repeat(2) { attempt ->
                runCatching {
                    val conn = openConnectionFollowingRedirects(trimmed) ?: return@runCatching
                    try {
                        if (conn.responseCode in 200..299) {
                            val ct = conn.contentType
                            conn.inputStream.use { input ->
                                tmp.outputStream().use { out -> input.copyTo(out) }
                            }
                            if (tmp.length() > 0L && !looksLikeTextError(tmp)) {
                                val head = ByteArray(16)
                                val n = runCatching { tmp.inputStream().use { it.read(head) } }.getOrDefault(0)
                                val urlExt = cleanExtension(trimmed).takeIf { it in audioExts }
                                val finalExt = urlExt ?: detectAudioExtension(head, n, ct) ?: "mp3"
                                val dst = java.io.File(dir, "$key.$finalExt")
                                if (moveTmpToDst(tmp, dst)) {
                                    return@withContext dst
                                }
                            }
                        }
                    } finally {
                        conn.disconnect()
                    }
                }
                runCatching { if (tmp.exists()) tmp.delete() }
                if (attempt == 0) kotlinx.coroutines.delay(700L)
            }
            null
        }
}

@Composable
fun JeffRemoteImageShimmer(
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val transition = androidx.compose.animation.core.rememberInfiniteTransition(label = "jeff_img_shimmer")
    val shift = transition.animateFloat(
        initialValue = -300f,
        targetValue = 900f,
        animationSpec = androidx.compose.animation.core.infiniteRepeatable(
            animation = androidx.compose.animation.core.tween(
                durationMillis = 1350,
                easing = androidx.compose.animation.core.LinearEasing,
            ),
            repeatMode = androidx.compose.animation.core.RepeatMode.Restart,
        ),
        label = "jeff_img_shimmer_x",
    ).value
    val base = MaterialTheme.colorScheme.surfaceContainerHigh
    val highlight = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f)
    val brush = androidx.compose.ui.graphics.Brush.linearGradient(
        colors = listOf(base, highlight, base),
        start = androidx.compose.ui.geometry.Offset(shift, 0f),
        end = androidx.compose.ui.geometry.Offset(shift + 320f, 180f),
    )
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(brush),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            androidx.compose.material3.CircularProgressIndicator(
                modifier = Modifier.size(20.dp),
                strokeWidth = 2.dp,
                color = Color(0xFF38BDF8),
            )
            Text(
                text = JeffI18n.pick(context, "Loading media...", "در حال آماده‌سازی تصویر..."),
                fontSize = 12.sp,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

object JeffVideoLinkExtractor {
    private val linkRegex = Regex("https?://[^\\s)\\]>\"']+", RegexOption.IGNORE_CASE)

    fun extractVideoUrls(text: String): List<String> {
        val out = LinkedHashSet<String>()
        for (m in linkRegex.findAll(text)) {
            val raw = m.value.trimEnd('.', ',', ';', ':', '!', '?')
            val low = raw.lowercase(Locale.ROOT)
            val cleanPath = low.substringBefore('?')
            val isVid = "youtube.com/watch" in low || "youtu.be/" in low || "youtube.com/shorts/" in low ||
                "vimeo.com/" in low || "aparat.com/v/" in low ||
                cleanPath.endsWith(".mp4") || cleanPath.endsWith(".mov") ||
                cleanPath.endsWith(".webm") || cleanPath.endsWith(".m4v")
            if (isVid) out.add(raw)
            if (out.size >= 3) break
        }
        return out.toList()
    }

    fun youtubeEmbedUrl(rawUrl: String): String? {
        val low = rawUrl.lowercase(Locale.ROOT)
        val vid = when {
            "youtu.be/" in low -> rawUrl.substringAfter("youtu.be/").substringBefore('?').substringBefore('&').trim('/')
            "youtube.com/shorts/" in low -> rawUrl.substringAfter("youtube.com/shorts/").substringBefore('?').substringBefore('/').trim('/')
            "youtube.com/watch" in low -> android.net.Uri.parse(rawUrl).getQueryParameter("v")
            else -> null
        }?.trim()
        return if (!vid.isNullOrBlank()) "https://www.youtube-nocookie.com/embed/$vid?playsinline=1&autoplay=1" else null
    }
}

@Composable
fun JeffDeepResearchHoverCard(modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val steps = when (JeffI18n.langCode(context)) {
        "fa" -> listOf("جستجوی منابع معتبر...", "بررسی و تطبیق داده‌ها...", "نگارش گزارش جامع...")
        "ar" -> listOf("البحث في المصادر...", "تحليل البيانات...", "إعداد التقرير الشامل...")
        else -> listOf("Searching sources...", "Cross-checking findings...", "Synthesizing full report...")
    }
    var idx by remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        while (true) {
            kotlinx.coroutines.delay(2600L)
            idx = (idx + 1) % steps.size
        }
    }
    val dir = if (JeffI18n.isRTL(context)) LayoutDirection.Rtl else LayoutDirection.Ltr
    CompositionLocalProvider(LocalLayoutDirection provides dir) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = modifier
                .fillMaxWidth()
                .padding(top = 6.dp, bottom = 10.dp)
                .clip(RoundedCornerShape(14.dp))
                .background(MaterialTheme.colorScheme.surfaceContainerLow)
                .border(1.dp, Color(0xFF38BDF8).copy(alpha = 0.35f), RoundedCornerShape(14.dp))
                .padding(horizontal = 14.dp, vertical = 12.dp),
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(34.dp)
                    .background(Color(0xFF38BDF8).copy(alpha = 0.16f), CircleShape),
            ) {
                Icon(Icons.Default.Public, contentDescription = null, tint = Color(0xFF38BDF8), modifier = Modifier.size(18.dp))
            }
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = JeffI18n.pick(context, "Deep Research in Progress", "تحقیق عمیق در حال انجام است"),
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurface,
                )
                Text(
                    text = steps[idx % steps.size],
                    fontSize = 11.5.sp,
                    color = Color(0xFF38BDF8),
                )
            }
            CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = Color(0xFF38BDF8))
        }
    }
}

@Composable
fun JeffInAppVideoDialog(url: String, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val loadUrl = remember(url) { JeffVideoLinkExtractor.youtubeEmbedUrl(url) ?: url }
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        Surface(modifier = Modifier.fillMaxSize(), color = Color.Black) {
            Column(modifier = Modifier.fillMaxSize()) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(Color(0xFF101318))
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                ) {
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Default.Close, contentDescription = null, tint = Color.White)
                    }
                    Text(
                        text = JeffI18n.pick(context, "Video Player", "پخش ویدیو"),
                        color = Color.White,
                        fontSize = 15.sp,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
                AndroidView(
                    factory = { ctx ->
                        android.webkit.WebView(ctx).apply {
                            settings.javaScriptEnabled = true
                            settings.domStorageEnabled = true
                            settings.mediaPlaybackRequiresUserGesture = false
                            setBackgroundColor(android.graphics.Color.BLACK)
                            webChromeClient = android.webkit.WebChromeClient()
                            webViewClient = android.webkit.WebViewClient()
                            loadUrl(loadUrl)
                        }
                    },
                    modifier = Modifier.weight(1f).fillMaxWidth(),
                )
            }
        }
    }
}

@Composable
fun JeffVideoLinkCards(urls: List<String>, modifier: Modifier = Modifier) {
    if (urls.isEmpty()) return
    val context = LocalContext.current
    var playingUrl by remember { mutableStateOf<String?>(null) }
    playingUrl?.let { target ->
        JeffInAppVideoDialog(url = target, onDismiss = { playingUrl = null })
    }
    Column(modifier = modifier.padding(vertical = 6.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        urls.forEach { u ->
            val isYT = "youtu" in u.lowercase(Locale.ROOT)
            val host = runCatching { android.net.Uri.parse(u).host }.getOrNull() ?: u
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(MaterialTheme.colorScheme.surfaceContainerLow)
                    .border(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f), RoundedCornerShape(14.dp))
                    .clickable { playingUrl = u }
                    .padding(horizontal = 12.dp, vertical = 10.dp),
            ) {
                Icon(
                    Icons.Default.PlayCircle,
                    contentDescription = null,
                    tint = if (isYT) Color(0xFFFF3B30) else Color(0xFF38BDF8),
                    modifier = Modifier.size(26.dp),
                )
                Spacer(Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = if (isYT) JeffI18n.pick(context, "Watch Video in App", "پخش ویدیو در برنامه")
                        else JeffI18n.pick(context, "Play Video", "پخش ویدیو"),
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = MaterialTheme.colorScheme.onSurface,
                    )
                    Text(text = host, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                Icon(Icons.Default.ChevronRight, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(18.dp))
            }
        }
    }
}


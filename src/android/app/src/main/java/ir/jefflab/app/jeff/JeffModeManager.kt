package ir.jefflab.app.jeff

import android.content.Context
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.tween
import androidx.compose.material.icons.filled.AutoAwesome

enum class JeffChatMode(val wireValue: String) {
    DO("do"),
    CHAT("chat"),
}

data class JeffPromptSuggestion(val title: String, val prompt: String)

object JeffModeManager {
    private const val PREFS_NAME = "jeff_mode_prefs_v4"
    private const val KEY_MODE = "mode"

    @Volatile
    private var initialized = false

    @Volatile
    var wireValue: String = "do"
        private set

    private val _mode = MutableStateFlow(JeffChatMode.DO)
    val mode: StateFlow<JeffChatMode> = _mode.asStateFlow()

    fun init(context: Context) {
        if (initialized) return
        val raw = runCatching {
            context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_MODE, "do")
        }.getOrNull() ?: "do"
        val resolved = if (raw == "chat") JeffChatMode.CHAT else JeffChatMode.DO
        wireValue = resolved.wireValue
        _mode.value = resolved
        initialized = true
    }

    fun isDoMode(): Boolean = wireValue != "chat"

    fun setMode(context: Context, next: JeffChatMode) {
        wireValue = next.wireValue
        _mode.value = next
        initialized = true
        runCatching {
            context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit().putString(KEY_MODE, next.wireValue).apply()
        }
    }

    fun cleanChatSystemPrompt(isFa: Boolean): String = if (isFa) {
        "شما دستیار هوش مصنوعی Jeff هستید و اکنون در حالت گفتگو (Chat Mode) قرار دارید. " +
            "در این حالت فقط ابزارهای ترمینال لینوکس، فایل‌های سیستم و مرورگر عامل غیرفعال هستند، اما قابلیت‌های داخلی مثل ساخت/ویرایش تصویر، تولید پیام صوتی (ویس) و جستجوی وب کاملاً فعال‌اند. " +
            "اگر کاربر لینک ویدیو یا یوتیوب خواست، لینک مستقیم را در پاسخ بیاور تا در برنامه پخش شود. پاسخ‌ها را طبیعی، روان و به زبان کاربر بنویس."
    } else {
        "You are Jeff AI assistant in direct Chat Mode. " +
            "Local Linux shell, workspace file, and agent browser tools are disabled in this mode, while built-in image creation/editing, voice/TTS audio generation, and web search remain active. " +
            "Reply naturally, accurately, and concisely in the user's language."
    } else {
        "You are Jeff AI assistant in direct Chat Mode. " +
            "System shell, file, browser, and agentic tools are intentionally disabled in this mode. " +
            "Reply naturally, accurately, and concisely in the user's language."
    }

    fun suggestions(modelId: String, isDo: Boolean, isFa: Boolean): List<JeffPromptSuggestion> {
        val mk = modelId.lowercase()
        return when {
            "ultra" in mk -> if (isDo) {
                if (isFa) listOf(
                    JeffPromptSuggestion("ساخت پروژه کامل", "یک اپلیکیشن وب مدرن چندصفحه‌ای بساز و در workspace تستش کن."),
                    JeffPromptSuggestion("تحلیل فایل و رسانه", "فایل یا ویدیویی که می‌فرستم را دقیق تحلیل و خلاصه کن."),
                    JeffPromptSuggestion("ممیزی عمیق کد", "فایل‌های پروژه را از نظر امنیت و سرعت بررسی و گزارش بده."),
                    JeffPromptSuggestion("پژوهش چندمرحله‌ای", "مقایسه جامع معماری سرور مقیاس‌پذیر برای ۱۰۰ هزار کاربر بنویس."),
                ) else listOf(
                    JeffPromptSuggestion("Build a full web app", "Create a responsive multi-section web app in workspace and verify it."),
                    JeffPromptSuggestion("Analyze media & docs", "Inspect the file, audio, or video I share and write a crisp summary."),
                    JeffPromptSuggestion("Deep code audit", "Audit workspace files for security, memory, and latency bottlenecks."),
                    JeffPromptSuggestion("Multi-step research", "Compare scalable cloud architectures in a structured decision table."),
                )
            } else {
                if (isFa) listOf(
                    JeffPromptSuggestion("استدلال عمیق", "یک الگوریتم بهینه زمان‌بندی تسک با تحلیل پیچیدگی طراحی کن."),
                    JeffPromptSuggestion("معماری سیستم", "یک بک‌اند پایدار برای ۱۰۰ هزار کاربر هم‌زمان طراحی کن."),
                    JeffPromptSuggestion("نگارش حرفه‌ای", "یک طرح فنی و اجرایی برای معرفی محصول هوش مصنوعی بنویس."),
                    JeffPromptSuggestion("تصویر استودیویی", "یک تصویر مینیمال و سینمایی با نورپردازی حرفه‌ای بساز."),
                ) else listOf(
                    JeffPromptSuggestion("Deep reasoning", "Design an optimal scheduling algorithm with complexity trade-offs."),
                    JeffPromptSuggestion("System architecture", "Architect a fault-tolerant backend for 100k concurrent users."),
                    JeffPromptSuggestion("Executive brief", "Write a clear technical specification and launch summary."),
                    JeffPromptSuggestion("Studio image", "Generate a minimalist, studio-lit hero image for a tech app."),
                )
            }
            "max" in mk -> if (isDo) {
                if (isFa) listOf(
                    JeffPromptSuggestion("کدنویسی و اجرا", "یک اسکریپت پایتون برای پردازش داده بنویس و اجرا کن."),
                    JeffPromptSuggestion("بررسی PDF", "فایل PDF پیوست‌شده را بخوان و نکات کلیدی را فهرست کن."),
                    JeffPromptSuggestion("رفع خطای پروژه", "علت خطاهای فایل‌های فعلی را پیدا و اصلاح کن."),
                    JeffPromptSuggestion("مستندسازی", "برای فایل‌های موجود مستندات Markdown تمیز بنویس."),
                ) else listOf(
                    JeffPromptSuggestion("Code & execute", "Write a Python data pipeline script in workspace and run it."),
                    JeffPromptSuggestion("Analyze long PDF", "Read an attached PDF and extract every key finding."),
                    JeffPromptSuggestion("Debug workspace", "Find the root cause of errors in project files and fix them."),
                    JeffPromptSuggestion("Generate docs", "Create clean Markdown documentation for the workspace."),
                )
            } else {
                if (isFa) listOf(
                    JeffPromptSuggestion("بازنویسی کد", "این کد را از نظر خوانایی و سرعت بهینه کن."),
                    JeffPromptSuggestion("مقایسه فنی", "مزایا و معایب این دو رویکرد را در یک جدول مقایسه کن."),
                    JeffPromptSuggestion("پوستر مدرن", "یک پوستر مینیمال تیره برای معرفی محصول بساز."),
                    JeffPromptSuggestion("ترجمه تخصصی", "این متن مهندسی را روان و دقیق ترجمه کن."),
                ) else listOf(
                    JeffPromptSuggestion("Refactor code", "Refactor my snippet for edge cases, clarity, and speed."),
                    JeffPromptSuggestion("Compare options", "Compare two technical approaches in a crisp table."),
                    JeffPromptSuggestion("Create poster", "Generate a sleek dark-mode editorial poster."),
                    JeffPromptSuggestion("Tech digest", "Summarize a dense technical article into key takeaways."),
                )
            }
            "thund" in mk -> if (isDo) {
                if (isFa) listOf(
                    JeffPromptSuggestion("اجرای دستور لینوکس", "وضعیت فایل‌ها و پوشه workspace را بررسی و گزارش بده."),
                    JeffPromptSuggestion("جستجو در وب", "بهترین روش‌های کش API را پیدا و خلاصه کن."),
                    JeffPromptSuggestion("مرتب‌سازی CSV", "داده‌های CSV را پاک‌سازی و گزارش خلاصه بساز."),
                    JeffPromptSuggestion("صفحه وب سریع", "یک صفحه HTML واکنش‌گرا بساز و آماده نمایش کن."),
                ) else listOf(
                    JeffPromptSuggestion("Linux task", "Inspect workspace files and report a quick status."),
                    JeffPromptSuggestion("Web research", "Search mobile API caching best practices and summarize."),
                    JeffPromptSuggestion("Clean CSV data", "Parse a CSV in workspace and generate a summary report."),
                    JeffPromptSuggestion("Quick HTML UI", "Build a clean responsive HTML card and preview it."),
                )
            } else {
                if (isFa) listOf(
                    JeffPromptSuggestion("کدنویسی چابک", "یک کامپوننت مدرن و آماده استفاده بنویس."),
                    JeffPromptSuggestion("ساختار گزارش", "چهارچوب یک تحقیق منظم را مرحله‌به‌مرحله بچین."),
                    JeffPromptSuggestion("طراحی آیکون", "یک آیکون هندسی آبی مینیمال روی پس‌زمینه تیره بساز."),
                    JeffPromptSuggestion("ایمیل رسمی", "یک ایمیل کوتاه و حرفه‌ای برای پیگیری همکاری بنویس."),
                ) else listOf(
                    JeffPromptSuggestion("Fast coding", "Write a clean, reusable component with minimal code."),
                    ("Research outline" to "Outline a well-structured technical research report.").let { JeffPromptSuggestion(it.first, it.second) },
                    JeffPromptSuggestion("Design icon", "Generate a minimal geometric blue icon on dark background."),
                    JeffPromptSuggestion("Polish email", "Rewrite a draft into a confident professional email."),
                )
            }
            else -> if (isDo) {
                if (isFa) listOf(
                    JeffPromptSuggestion("مرتب‌سازی فایل", "فایل‌های workspace را دسته‌بندی و پوشه‌بندی تمیز بساز."),
                    JeffPromptSuggestion("اسکریپت سریع", "یک دستور شل برای تغییر نام دسته‌ای فایل‌ها اجرا کن."),
                    JeffPromptSuggestion("خلاصه لینک", "محتوای یک لینک را بخوان و ۳ نکته اصلی‌اش را بگو."),
                    JeffPromptSuggestion("یادداشت منظم", "متن نامرتب را به یک فایل Markdown مرتب تبدیل کن."),
                ) else listOf(
                    JeffPromptSuggestion("Organize files", "List workspace files and organize them cleanly."),
                    JeffPromptSuggestion("Quick script", "Run a quick shell script to batch-rename files."),
                    JeffPromptSuggestion("Web digest", "Fetch a link and extract the top 3 takeaways."),
                    JeffPromptSuggestion("Clean notes", "Convert rough notes into a tidy Markdown file."),
                )
            } else {
                if (isFa) listOf(
                    JeffPromptSuggestion("پاسخ سریع", "تفاوت REST و WebSocket را خیلی ساده در ۵ خط بگو."),
                    JeffPromptSuggestion("ترجمه روان", "این پیام را با لحن طبیعی و حرفه‌ای به انگلیسی ترجمه کن."),
                    JeffPromptSuggestion("خلاصه‌سازی", "این متن طولانی را در چند بولت کوتاه جمع‌بندی کن."),
                    JeffPromptSuggestion("ایده تیتر", "۵ تیتر خلاقانه برای معرفی اپلیکیشن هوش مصنوعی بده."),
                ) else listOf(
                    JeffPromptSuggestion("Quick answer", "Explain REST vs WebSockets simply in 5 crisp lines."),
                    JeffPromptSuggestion("Smooth translate", "Translate a message into natural, polished English."),
                    JeffPromptSuggestion("Summarize", "Condense a long text into short actionable bullets."),
                    JeffPromptSuggestion("Brainstorm", "Suggest 5 sharp headlines for launching an AI app."),
                )
            }
        }
    }
}

@Composable
fun JeffModeTogglePill(modifier: Modifier = Modifier) {
    val context = LocalContext.current
    JeffModeManager.init(context)
    val mode by JeffModeManager.mode.collectAsState()
    val isDo = mode == JeffChatMode.DO
    val isFa = ir.jefflab.app.ui.jeff.JeffI18n.isPersian(context)
    val accent = Color(0xFF38BDF8)

    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(999.dp),
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        border = BorderStroke(0.8.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.6f)),
    ) {
        Row(
            modifier = Modifier.padding(3.dp),
            horizontalArrangement = Arrangement.spacedBy(2.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(if (!isDo) MaterialTheme.colorScheme.primary.copy(alpha = 0.16f) else Color.Transparent)
                    .clickable { JeffModeManager.setMode(context, JeffChatMode.CHAT) }
                    .padding(horizontal = 9.dp, vertical = 4.dp),
            ) {
                Text(
                    text = if (isFa) "چت" else "Chat",
                    fontSize = 11.sp,
                    fontWeight = if (!isDo) FontWeight.Bold else FontWeight.Medium,
                    color = if (!isDo) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                )
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(if (isDo) accent.copy(alpha = 0.22f) else Color.Transparent)
                    .clickable { JeffModeManager.setMode(context, JeffChatMode.DO) }
                    .padding(horizontal = 9.dp, vertical = 4.dp),
            ) {
                Text(
                    text = if (isFa) "انجام" else "Do",
                    fontSize = 11.sp,
                    fontWeight = if (isDo) FontWeight.Bold else FontWeight.Medium,
                    color = if (isDo) accent else MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                )
            }
        }
    }
}

@Composable
fun JeffEmptyModelSuggestions(
    modelId: String,
    onPick: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    JeffModeManager.init(context)
    val mode by JeffModeManager.mode.collectAsState()
    val isDo = mode == JeffChatMode.DO
    val isFa = ir.jefflab.app.ui.jeff.JeffI18n.isPersian(context)
    val cards = JeffModeManager.suggestions(modelId, isDo, isFa)
    val accent = if (isDo) Color(0xFF38BDF8) else Color(0xFF34D399)
    val modelName = when {
        "ultra" in modelId.lowercase() -> "Jeff 4.0 Ultra"
        "max" in modelId.lowercase() -> "Jeff 4.0 Max"
        "thund" in modelId.lowercase() -> "Jeff 4.0 Thund"
        else -> "Jeff 4.0 Lite"
    }

    AnimatedContent(
        targetState = Triple(modelName, isDo, ir.jefflab.app.ui.jeff.JeffI18n.langCode(context)),
        transitionSpec = { fadeIn(tween(220)) togetherWith fadeOut(tween(180)) },
        label = "jeff_suggestions_anim",
        modifier = modifier,
    ) { _ ->
    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Box(Modifier.size(7.dp).clip(CircleShape).background(accent))
            Text(modelName, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = MaterialTheme.colorScheme.onSurface)
            Surface(shape = RoundedCornerShape(999.dp), color = accent.copy(alpha = 0.14f)) {
                Text(
                    text = if (isDo) (if (isFa) "حالت انجام" else "Do Mode") else (if (isFa) "حالت چت" else "Chat Mode"),
                    fontSize = 10.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = accent,
                    modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp),
                )
            }
        }
        Text(
            text = if (isDo) {
                if (isFa) "ابزارهای لینوکس، فایل، مرورگر و ایجنت فعال است" else "Shell, files, browser & full agent tools active"
            } else {
                if (isFa) "گفتگوی مستقیم و سریع بدون ابزارهای سیستمی" else "Fast direct chat with agentic tools paused"
            },
            fontSize = 12.sp,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        cards.chunked(2).forEach { pair ->
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                pair.forEach { card ->
                    Surface(
                        onClick = { onPick(card.prompt) },
                        shape = RoundedCornerShape(14.dp),
                        color = MaterialTheme.colorScheme.surfaceContainerLow,
                        border = BorderStroke(0.8.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f)),
                        modifier = Modifier.weight(1f).height(88.dp),
                    ) {
                        Column(
                            modifier = Modifier.padding(12.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp),
                        ) {
                            Text(card.title, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(card.prompt, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                    }
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
    }
}

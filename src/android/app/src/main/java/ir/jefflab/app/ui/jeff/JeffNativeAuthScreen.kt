package ir.jefflab.app.ui.jeff

import androidx.compose.material3.Checkbox
import androidx.compose.foundation.clickable
import androidx.compose.ui.text.style.TextDecoration

import android.app.DatePickerDialog
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Block
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Cancel
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.RadioButtonUnchecked
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material.icons.outlined.WifiOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ir.jefflab.app.R
import ir.jefflab.app.data.repository.ProviderRepository
import ir.jefflab.app.jeff.JeffAuthState
import ir.jefflab.app.jeff.JeffLabAuthManager
import ir.jefflab.app.jeff.JeffNetworkErrorType
import kotlinx.coroutines.launch
import java.util.Calendar
import java.util.Locale
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.graphics.Movie
import android.graphics.drawable.AnimatedImageDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.ImageView
import androidx.annotation.RawRes
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.ui.viewinterop.AndroidView
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

private enum class JeffAuthTab { LOGIN, REGISTER, FORGOT }

private fun normalizeDigits(raw: String): String {
    val sb = StringBuilder(raw.length)
    for (ch in raw) {
        val code = ch.code
        when {
            code in 1776..1785 -> sb.append(Char(48 + (code - 1776)))
            code in 1632..1641 -> sb.append(Char(48 + (code - 1632)))
            ch == '/' -> sb.append('-')
            else -> sb.append(ch)
        }
    }
    return sb.toString().trim()
}

private fun isValidBirthDateInput(raw: String): Boolean {
    val norm = normalizeDigits(raw)
    val m = Regex("^([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})$").matchEntire(norm) ?: return false
    val y = m.groupValues[1].toIntOrNull() ?: return false
    val mo = m.groupValues[2].toIntOrNull() ?: return false
    val d = m.groupValues[3].toIntOrNull() ?: return false
    if (mo !in 1..12 || d !in 1..31) return false
    return (y in 1300..1405 && d <= (if (mo <= 6) 31 else 30)) || (y in 1920..2026)
}

private data class PasswordStrengthEval(
    val hasMinLen: Boolean,
    val hasMaxLen: Boolean,
    val hasSpace: Boolean,
    val hasNonAscii: Boolean,
    val hasLatinLetter: Boolean,
    val hasAsciiDigit: Boolean,
    val hasSpecial: Boolean,
    val score: Int,
) {
    val hasInvalidChars: Boolean
        get() = hasSpace || hasNonAscii
    val isAsciiStandard: Boolean
        get() = !hasSpace && !hasNonAscii
    val isValid: Boolean
        get() = hasMinLen && hasMaxLen && isAsciiStandard && hasLatinLetter && hasAsciiDigit
}

private fun hasInvalidPasswordChars(pw: String): Boolean =
    pw.any { it.isWhitespace() || it.code !in 0x21..0x7E }

private fun evaluatePasswordStrength(pw: String): PasswordStrengthEval {
    val hasMinLen = pw.length >= 8
    val hasMaxLen = pw.length <= 128
    val hasSpace = pw.any { it.isWhitespace() }
    val hasNonAscii = pw.any { !it.isWhitespace() && it.code !in 0x21..0x7E }
    val hasLatinLetter = pw.any { it in 'a'..'z' || it in 'A'..'Z' }
    val hasAsciiDigit = pw.any { it in '0'..'9' }
    val hasSpecial = pw.any { ch ->
        ch.code in 0x21..0x7E && ch !in 'a'..'z' && ch !in 'A'..'Z' && ch !in '0'..'9'
    }
    var score = 0
    if (pw.isNotEmpty()) {
        if (hasSpace || hasNonAscii) {
            score = 1
        } else {
            if (hasMinLen) score++
            if (hasLatinLetter && hasAsciiDigit) score++
            if (pw.length >= 10 && hasSpecial) score++
            if (score == 0) score = 1
        }
    }
    return PasswordStrengthEval(
        hasMinLen = hasMinLen,
        hasMaxLen = hasMaxLen,
        hasSpace = hasSpace,
        hasNonAscii = hasNonAscii,
        hasLatinLetter = hasLatinLetter,
        hasAsciiDigit = hasAsciiDigit,
        hasSpecial = hasSpecial,
        score = score.coerceIn(0, 3),
    )
}

private fun validatePasswordError(context: android.content.Context, pw: String): String? {
    val ev = evaluatePasswordStrength(pw)
    return when {
        !ev.hasMinLen -> context.getString(R.string.jeff_auth_err_password_weak)
        !ev.hasMaxLen -> context.getString(R.string.jeff_pw_err_too_long)
        ev.hasSpace -> context.getString(R.string.jeff_pw_err_space)
        ev.hasNonAscii -> context.getString(R.string.jeff_pw_err_non_ascii)
        !ev.hasLatinLetter || !ev.hasAsciiDigit -> context.getString(R.string.jeff_auth_err_password_weak)
        else -> null
    }
}

private fun hasLetterAndDigit(pw: String): Boolean =
    evaluatePasswordStrength(pw).isValid

@Composable
private fun JeffPasswordStrengthCard(password: String) {
    val eval = evaluatePasswordStrength(password)
    val errRed = Color(0xFFEF5350)
    val warnAmber = Color(0xFFE6B85C)
    val okGreen = Color(0xFF4CAF50)

    val activeColor = when {
        password.isEmpty() -> MaterialTheme.colorScheme.outlineVariant
        eval.hasInvalidChars -> errRed
        eval.score <= 1 -> errRed
        eval.score == 2 -> warnAmber
        else -> okGreen
    }
    val strengthText = when {
        password.isEmpty() -> stringResource(R.string.jeff_pw_strength_required)
        eval.hasSpace -> stringResource(R.string.jeff_pw_err_space)
        eval.hasNonAscii -> stringResource(R.string.jeff_pw_req_ascii_only)
        eval.score <= 1 -> stringResource(R.string.jeff_pw_strength_weak)
        eval.score == 2 -> stringResource(R.string.jeff_pw_strength_standard)
        else -> stringResource(R.string.jeff_pw_strength_strong)
    }

    Surface(
        shape = RoundedCornerShape(12.dp),
        color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.35f),
        border = BorderStroke(
            1.dp,
            if (eval.hasInvalidChars) errRed.copy(alpha = 0.7f)
            else MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f),
        ),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = stringResource(R.string.jeff_pw_strength_label),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Spacer(Modifier.width(8.dp))
                Text(
                    text = strengthText,
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    color = if (password.isNotEmpty()) activeColor else MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.End,
                    modifier = Modifier.weight(1f, fill = false),
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                for (seg in 1..3) {
                    val lit = if (eval.hasInvalidChars) seg == 1 else eval.score >= seg
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(5.dp)
                            .clip(RoundedCornerShape(3.dp))
                            .background(
                                if (lit) activeColor
                                else MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f),
                            ),
                    )
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                PasswordRequirementRow(
                    met = password.isNotEmpty() && eval.isAsciiStandard,
                    failed = eval.hasInvalidChars,
                    label = stringResource(R.string.jeff_pw_req_ascii_only),
                )
                PasswordRequirementRow(
                    met = eval.hasMinLen,
                    failed = false,
                    label = stringResource(R.string.jeff_pw_req_length),
                )
                PasswordRequirementRow(
                    met = eval.hasLatinLetter,
                    failed = false,
                    label = stringResource(R.string.jeff_pw_req_letter),
                )
                PasswordRequirementRow(
                    met = eval.hasAsciiDigit,
                    failed = false,
                    label = stringResource(R.string.jeff_pw_req_digit),
                )
            }
        }
    }
}

@Composable
private fun PasswordRequirementRow(met: Boolean, failed: Boolean, label: String) {
    val okGreen = Color(0xFF4CAF50)
    val errRed = Color(0xFFEF5350)
    val tintColor = when {
        failed -> errRed
        met -> okGreen
        else -> MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.65f)
    }
    val textColor = when {
        failed -> errRed
        met -> okGreen
        else -> MaterialTheme.colorScheme.onSurfaceVariant
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(
            imageVector = when {
                failed -> Icons.Outlined.Cancel
                met -> Icons.Outlined.CheckCircle
                else -> Icons.Outlined.RadioButtonUnchecked
            },
            contentDescription = null,
            tint = tintColor,
            modifier = Modifier.size(15.dp),
        )
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = textColor,
        )
    }
}


// === JEFF_CINEMATIC_INTRO_START ===
private data class JeffRealWorldCue(
    val tagEn: String,
    val tagFa: String,
    val titleEn: String,
    val titleFa: String,
    val descEn: String,
    val descFa: String,
)

private val JEFF_REAL_WORLD_CUES = listOf(
    JeffRealWorldCue(
        tagEn = "Automation & Execution",
        tagFa = "اتوماسیون و اجرای واقعی",
        titleEn = "Built for real-world action",
        titleFa = "ساخته‌شده برای اجرای کارهای واقعی",
        descEn = "Runs commands, organizes files, and automates multi-step workflows.",
        descFa = "ابزارها را اجرا می‌کند، فایل‌ها را مدیریت می‌کند و تسک‌های چندمرحله‌ای را پیش می‌برد.",
    ),
    JeffRealWorldCue(
        tagEn = "Software Engineering",
        tagFa = "برنامه‌نویسی حرفه‌ای",
        titleEn = "Write, debug, and ship code",
        titleFa = "کدنویسی، دیباگ و تحویل سریع پروژه",
        descEn = "Reads your project, fixes bugs, and builds production features end to end.",
        descFa = "کدها را تحلیل می‌کند، خطاها را می‌گیرد و فیچرهای واقعی را تا انتها پیاده می‌کند.",
    ),
    JeffRealWorldCue(
        tagEn = "Markets & Analytics",
        tagFa = "تحلیل بازار و داده",
        titleEn = "Turn raw data into clarity",
        titleFa = "تبدیل داده‌های پیچیده به تصمیم شفاف",
        descEn = "Analyzes market charts, trends, and structured datasets in seconds.",
        descFa = "نمودارهای بازار، روندها و داده‌های تحلیلی را در چند ثانیه جمع‌بندی می‌کند.",
    ),
    JeffRealWorldCue(
        tagEn = "Teams & Strategy",
        tagFa = "همراه تیم و جلسات",
        titleEn = "From meetings to action plans",
        titleFa = "از جلسه تا برنامه عملیاتی دقیق",
        descEn = "Drafts proposals, summarizes decisions, and prepares executive briefs.",
        descFa = "صورت‌جلسات را خلاصه می‌کند، پروپوزال می‌نویسد و نقشه راه دقیق می‌چیند.",
    ),
    JeffRealWorldCue(
        tagEn = "Finance & Accounting",
        tagFa = "دقت مالی و حسابداری",
        titleEn = "Numbers checked with precision",
        titleFa = "محاسبات، جداول و گزارش‌های مالی دقیق",
        descEn = "Reconciles tables, invoices, and financial calculations without friction.",
        descFa = "اعداد، فاکتورها و گزارش‌های مالی را با دقت بالا بررسی و مرتب می‌کند.",
    ),
)

private fun isJeffPersianUi(context: android.content.Context): Boolean {
    val cfg = context.resources.configuration
    val lang = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !cfg.locales.isEmpty) {
        cfg.locales[0].language
    } else {
        @Suppress("DEPRECATION")
        cfg.locale?.language ?: Locale.getDefault().language
    }
    return lang.startsWith("fa", ignoreCase = true)
}

@Composable
private fun JeffOfflineGifView(
    @RawRes resId: Int,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        var drawable by remember(resId) { mutableStateOf<Drawable?>(null) }
        LaunchedEffect(resId) {
            drawable = withContext(Dispatchers.IO) {
                runCatching {
                    val src = ImageDecoder.createSource(context.resources, resId)
                    ImageDecoder.decodeDrawable(src)
                }.getOrNull()
            }
        }
        DisposableEffect(drawable) {
            val anim = drawable as? AnimatedImageDrawable
            anim?.repeatCount = AnimatedImageDrawable.REPEAT_INFINITE
            anim?.start()
            onDispose {
                anim?.stop()
            }
        }
        AndroidView(
            modifier = modifier,
            factory = { ctx ->
                ImageView(ctx).apply {
                    scaleType = ImageView.ScaleType.CENTER_CROP
                }
            },
            update = { iv ->
                if (iv.drawable !== drawable) {
                    iv.setImageDrawable(drawable)
                    (drawable as? AnimatedImageDrawable)?.start()
                }
            },
        )
    } else {
        @Suppress("DEPRECATION")
        AndroidView(
            modifier = modifier,
            factory = { ctx ->
                object : View(ctx) {
                    private var movie: Movie? = runCatching {
                        ctx.resources.openRawResource(resId).use { Movie.decodeStream(it) }
                    }.getOrNull()
                    private var startMs: Long = 0L

                    init {
                        setLayerType(LAYER_TYPE_SOFTWARE, null)
                    }

                    override fun onDraw(canvas: Canvas) {
                        super.onDraw(canvas)
                        val m = movie ?: return
                        if (m.width() <= 0 || m.height() <= 0 || width <= 0 || height <= 0) return
                        val now = SystemClock.uptimeMillis()
                        if (startMs == 0L) startMs = now
                        val dur = m.duration().takeIf { it > 0 } ?: 11750
                        m.setTime(((now - startMs) % dur).toInt())
                        val scale = maxOf(width.toFloat() / m.width(), height.toFloat() / m.height())
                        val dx = (width - m.width() * scale) / 2f
                        val dy = (height - m.height() * scale) / 2f
                        canvas.save()
                        canvas.translate(dx, dy)
                        canvas.scale(scale, scale)
                        m.draw(canvas, 0f, 0f)
                        canvas.restore()
                        postInvalidateOnAnimation()
                    }
                }
            },
        )
    }
}

@Composable
private fun JeffSceneProgressBars(
    count: Int,
    activeIndex: Int,
    modifier: Modifier = Modifier,
    activeColor: Color = Color.White,
    inactiveColor: Color = Color.White.copy(alpha = 0.22f),
) {
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        for (i in 0 until count) {
            val active = i == activeIndex
            Box(
                modifier = Modifier
                    .weight(if (active) 2.2f else 1f)
                    .height(3.dp)
                    .clip(CircleShape)
                    .background(if (active) activeColor else inactiveColor),
            )
        }
    }
}
// === JEFF_CINEMATIC_INTRO_END ===

@Composable
fun JeffStartupGateScreen(
    authState: JeffAuthState,
    providerRepository: ProviderRepository,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var signingOut by remember { mutableStateOf(false) }

    val isDark = MaterialTheme.colorScheme.background.let {
        (it.red * 0.299f + it.green * 0.587f + it.blue * 0.114f) < 0.5f
    }
    val bgBase = if (isDark) Color(0xFF050608) else Color(0xFFF2F2F7)
    val bgTop = if (isDark) Color(0xFF101827) else Color(0xFFE6EEFA)
    val bgMid = if (isDark) Color(0xFF06070A) else Color(0xFFF2F2F7)
    val cardBg = if (isDark) Color(0xFF0E131B) else Color.White
    val errorCardBg = if (isDark) Color(0xFF10151F) else Color.White
    val pillBg = if (isDark) Color.White.copy(alpha = 0.06f) else Color.White.copy(alpha = 0.92f)
    val borderStroke = if (isDark) Color.White.copy(alpha = 0.12f) else Color(0xFF0F172A).copy(alpha = 0.10f)
    val subtleBorder = if (isDark) Color.White.copy(alpha = 0.09f) else Color(0xFF0F172A).copy(alpha = 0.08f)
    val primaryText = if (isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (isDark) Color(0xFFB8C2D0) else Color(0xFF475569)
    val mutedText = if (isDark) Color(0xFF9AA4B2) else Color(0xFF64748B)
    val accentBlue = if (isDark) Color(0xFF8AB4F8) else Color(0xFF3686EE)
    val errorRed = if (isDark) Color(0xFFF28B82) else Color(0xFFDC2626)
    val scrimBase = if (isDark) Color(0xFF050608) else Color.White

    val isLoading = !authState.initialized ||
        authState.loading ||
        signingOut ||
        (authState.startupErrorType == JeffNetworkErrorType.NONE && !authState.isBanned)

    val infiniteTransition = rememberInfiniteTransition(label = "jeff_splash_pulse")
    val pulseScale by infiniteTransition.animateFloat(
        initialValue = 0.96f,
        targetValue = 1.05f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1250),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "pulse_scale",
    )
    val pulseAlpha by infiniteTransition.animateFloat(
        initialValue = 0.22f,
        targetValue = 0.55f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1250),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "pulse_alpha",
    )

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = bgBase,
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.verticalGradient(
                        colors = listOf(bgTop, bgMid, bgBase),
                    ),
                ),
            contentAlignment = Alignment.Center,
        ) {
            if (isLoading) {
                val isFa = isJeffPersianUi(context)
                var activeCueIdx by remember { mutableIntStateOf(0) }
                LaunchedEffect(Unit) {
                    while (true) {
                        delay(2350L)
                        activeCueIdx = (activeCueIdx + 1) % JEFF_REAL_WORLD_CUES.size
                    }
                }
                val cue = JEFF_REAL_WORLD_CUES[activeCueIdx]

                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .systemBarsPadding()
                        .padding(horizontal = 24.dp, vertical = 22.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.SpaceBetween,
                ) {
                    // Top Brand Pill
                    Surface(
                        shape = CircleShape,
                        color = pillBg,
                        border = BorderStroke(1.dp, borderStroke),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Image(
                                painter = painterResource(id = R.drawable.jeff_brand_logo),
                                contentDescription = stringResource(R.string.app_name),
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(22.dp)
                                    .clip(CircleShape),
                            )
                            Text(
                                text = "Jeff",
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold,
                                color = primaryText,
                            )
                            Box(
                                modifier = Modifier
                                    .size(7.dp)
                                    .scale(pulseScale)
                                    .alpha(pulseAlpha.coerceIn(0.45f, 1f))
                                    .clip(CircleShape)
                                    .background(accentBlue),
                            )
                        }
                    }

                    // Center Real-World Capability Showcase Card
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Surface(
                            shape = RoundedCornerShape(26.dp),
                            color = cardBg,
                            border = BorderStroke(1.dp, borderStroke),
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(310.dp),
                        ) {
                            Box(modifier = Modifier.fillMaxSize()) {
                                JeffOfflineGifView(
                                    resId = R.raw.jeff_intro,
                                    modifier = Modifier.fillMaxSize(),
                                )
                                Box(
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .background(
                                            Brush.verticalGradient(
                                                colors = listOf(
                                                    scrimBase.copy(alpha = if (isDark) 0.42f else 0.24f),
                                                    scrimBase.copy(alpha = if (isDark) 0.10f else 0.04f),
                                                    scrimBase.copy(alpha = if (isDark) 0.86f else 0.88f),
                                                    scrimBase.copy(alpha = 0.98f),
                                                ),
                                            ),
                                        ),
                                )
                                // Top subtle cue label
                                Surface(
                                    shape = CircleShape,
                                    color = scrimBase.copy(alpha = if (isDark) 0.62f else 0.84f),
                                    border = BorderStroke(1.dp, borderStroke),
                                    modifier = Modifier
                                        .align(Alignment.TopStart)
                                        .padding(14.dp),
                                ) {
                                    Text(
                                        text = if (isFa) "قابلیت‌های واقعی Jeff" else "What Jeff handles for you",
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = if (isDark) Color(0xFFD5DCE6) else Color(0xFF1E293B),
                                        modifier = Modifier.padding(horizontal = 11.dp, vertical = 5.dp),
                                    )
                                }

                                // Bottom rotating real-world capability cue
                                Column(
                                    modifier = Modifier
                                        .align(Alignment.BottomStart)
                                        .fillMaxWidth()
                                        .padding(18.dp),
                                ) {
                                    AnimatedContent(
                                        targetState = cue,
                                        transitionSpec = {
                                            (fadeIn(tween(380)) + slideInVertically(tween(380)) { it / 4 }) togetherWith
                                                (fadeOut(tween(260)) + slideOutVertically(tween(260)) { -it / 4 })
                                        },
                                        label = "jeff_connecting_cue",
                                    ) { item ->
                                        Column {
                                            Text(
                                                text = if (isFa) item.tagFa else item.tagEn,
                                                fontSize = 12.sp,
                                                fontWeight = FontWeight.SemiBold,
                                                color = accentBlue,
                                            )
                                            Spacer(Modifier.height(4.dp))
                                            Text(
                                                text = if (isFa) item.titleFa else item.titleEn,
                                                fontSize = 19.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = primaryText,
                                                lineHeight = 25.sp,
                                            )
                                            Spacer(Modifier.height(4.dp))
                                            Text(
                                                text = if (isFa) item.descFa else item.descEn,
                                                fontSize = 13.sp,
                                                color = secondaryText,
                                                lineHeight = 19.sp,
                                            )
                                        }
                                    }
                                    Spacer(Modifier.height(12.dp))
                                    JeffSceneProgressBars(
                                        count = JEFF_REAL_WORLD_CUES.size,
                                        activeIndex = activeCueIdx,
                                        modifier = Modifier.fillMaxWidth(0.55f),
                                        activeColor = primaryText,
                                        inactiveColor = primaryText.copy(alpha = if (isDark) 0.22f else 0.18f),
                                    )
                                }
                            }
                        }
                    }

                    // Bottom Connecting Status Pill
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = cardBg,
                        border = BorderStroke(1.dp, subtleBorder),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 18.dp, vertical = 15.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(14.dp),
                        ) {
                            CircularProgressIndicator(
                                modifier = Modifier.size(22.dp),
                                strokeWidth = 2.4.dp,
                                color = if (isDark) Color.White else accentBlue,
                                trackColor = (if (isDark) Color.White else accentBlue).copy(alpha = 0.16f),
                            )
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = stringResource(R.string.jeff_startup_checking_title),
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = primaryText,
                                )
                                Spacer(Modifier.height(2.dp))
                                Text(
                                    text = stringResource(R.string.jeff_startup_checking_subtitle),
                                    fontSize = 12.sp,
                                    color = mutedText,
                                )
                            }
                        }
                    }
                }
            } else {
                val effectiveType = if (authState.isBanned) {
                    JeffNetworkErrorType.BANNED
                } else {
                    authState.startupErrorType
                }

                val errIcon = when (effectiveType) {
                    JeffNetworkErrorType.NO_INTERNET -> Icons.Outlined.WifiOff
                    JeffNetworkErrorType.TIMEOUT -> Icons.Outlined.Schedule
                    JeffNetworkErrorType.SSL_ERROR -> Icons.Outlined.Lock
                    JeffNetworkErrorType.SERVER_ERROR -> Icons.Outlined.CloudOff
                    JeffNetworkErrorType.BANNED -> Icons.Outlined.Block
                    else -> Icons.Outlined.ErrorOutline
                }

                val errTitle = when (effectiveType) {
                    JeffNetworkErrorType.NO_INTERNET -> stringResource(R.string.jeff_startup_err_no_internet_title)
                    JeffNetworkErrorType.TIMEOUT -> stringResource(R.string.jeff_startup_err_timeout_title)
                    JeffNetworkErrorType.SSL_ERROR -> stringResource(R.string.jeff_startup_err_ssl_title)
                    JeffNetworkErrorType.SERVER_ERROR -> stringResource(R.string.jeff_startup_err_server_title)
                    JeffNetworkErrorType.BANNED -> stringResource(R.string.jeff_startup_err_banned_title)
                    else -> stringResource(R.string.jeff_startup_err_unknown_title)
                }

                val defaultBody = when (effectiveType) {
                    JeffNetworkErrorType.NO_INTERNET -> stringResource(R.string.jeff_startup_err_no_internet_body)
                    JeffNetworkErrorType.TIMEOUT -> stringResource(R.string.jeff_startup_err_timeout_body)
                    JeffNetworkErrorType.SSL_ERROR -> stringResource(R.string.jeff_startup_err_ssl_body)
                    JeffNetworkErrorType.SERVER_ERROR -> stringResource(R.string.jeff_startup_err_server_body)
                    JeffNetworkErrorType.BANNED -> localizeJeffError(context, authState.banReason)
                    else -> stringResource(R.string.jeff_startup_err_unknown_body)
                }

                val errBody = if (effectiveType == JeffNetworkErrorType.BANNED && !authState.banReason.isNullOrBlank()) {
                    localizeJeffError(context, authState.banReason)
                } else {
                    defaultBody
                }

                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .systemBarsPadding()
                        .padding(horizontal = 28.dp, vertical = 36.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.SpaceBetween,
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                        modifier = Modifier.padding(top = 8.dp),
                    ) {
                        Image(
                            painter = painterResource(id = R.drawable.jeff_brand_logo),
                            contentDescription = stringResource(R.string.app_name),
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .border(1.dp, accentBlue.copy(alpha = 0.4f), CircleShape),
                        )
                        Spacer(Modifier.width(10.dp))
                        Text(
                            text = stringResource(R.string.app_name),
                            fontSize = 20.sp,
                            fontWeight = FontWeight.Bold,
                            color = primaryText,
                        )
                    }

                    Surface(
                        shape = RoundedCornerShape(22.dp),
                        color = errorCardBg,
                        border = BorderStroke(1.dp, if (isDark) Color(0xFF1F293B) else borderStroke),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 24.dp, vertical = 30.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(68.dp)
                                    .clip(CircleShape)
                                    .background(errorRed.copy(alpha = 0.14f))
                                    .border(1.dp, errorRed.copy(alpha = 0.35f), CircleShape),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = errIcon,
                                    contentDescription = null,
                                    tint = errorRed,
                                    modifier = Modifier.size(34.dp),
                                )
                            }

                            Spacer(Modifier.height(20.dp))

                            Text(
                                text = errTitle,
                                fontSize = 20.sp,
                                fontWeight = FontWeight.Bold,
                                color = primaryText,
                                textAlign = TextAlign.Center,
                            )

                            Spacer(Modifier.height(10.dp))

                            Text(
                                text = errBody,
                                style = MaterialTheme.typography.bodyMedium,
                                color = secondaryText,
                                textAlign = TextAlign.Center,
                                lineHeight = 23.sp,
                            )
                        }
                    }

                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        if (effectiveType != JeffNetworkErrorType.BANNED) {
                            Button(
                                onClick = {
                                    scope.launch {
                                        JeffLabAuthManager.syncAndProvision(context, providerRepository)
                                    }
                                },
                                shape = RoundedCornerShape(14.dp),
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = accentBlue,
                                    contentColor = if (isDark) Color(0xFF0B1320) else Color.White,
                                ),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(52.dp),
                            ) {
                                Icon(
                                    imageVector = Icons.Outlined.Refresh,
                                    contentDescription = null,
                                    modifier = Modifier.size(20.dp),
                                )
                                Spacer(Modifier.width(8.dp))
                                Text(
                                    text = stringResource(R.string.jeff_startup_btn_retry),
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                            Spacer(Modifier.height(10.dp))
                        }

                        TextButton(
                            onClick = {
                                scope.launch {
                                    signingOut = true
                                    try {
                                        JeffLabAuthManager.logout(context, providerRepository)
                                    } finally {
                                        signingOut = false
                                    }
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(
                                text = stringResource(R.string.jeff_startup_btn_signout),
                                color = mutedText,
                                fontWeight = FontWeight.Medium,
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun JeffIntroWelcomeView(
    onLetsGo: () -> Unit,
) {
    val context = LocalContext.current
    val isFa = isJeffPersianUi(context)
    val isDark = MaterialTheme.colorScheme.background.let {
        (it.red * 0.299f + it.green * 0.587f + it.blue * 0.114f) < 0.5f
    }
    val bgBase = if (isDark) Color(0xFF050608) else Color(0xFFF2F2F7)
    val primaryText = if (isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (isDark) Color(0xFFB4BECC) else Color(0xFF475569)
    val footerText = if (isDark) Color(0xFF778294) else Color(0xFF64748B)
    val accentBlue = if (isDark) Color(0xFF8AB4F8) else Color(0xFF3686EE)
    val topPillBg = if (isDark) bgBase.copy(alpha = 0.66f) else Color.White.copy(alpha = 0.84f)
    val topBadgeBg = if (isDark) bgBase.copy(alpha = 0.55f) else Color.White.copy(alpha = 0.80f)
    val topPillStroke = if (isDark) Color.White.copy(alpha = 0.14f) else Color(0xFF0F172A).copy(alpha = 0.10f)

    var activeCueIdx by remember { mutableIntStateOf(0) }

    LaunchedEffect(Unit) {
        while (true) {
            delay(2350L)
            activeCueIdx = (activeCueIdx + 1) % JEFF_REAL_WORLD_CUES.size
        }
    }
    val cue = JEFF_REAL_WORLD_CUES[activeCueIdx]

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = bgBase,
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            // Full-bleed real-world GIF backdrop melting smoothly into current theme background
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(470.dp)
                    .align(Alignment.TopCenter),
            ) {
                JeffOfflineGifView(
                    resId = R.raw.jeff_intro,
                    modifier = Modifier.fillMaxSize(),
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.verticalGradient(
                                colors = listOf(
                                    bgBase.copy(alpha = if (isDark) 0.62f else 0.36f),
                                    bgBase.copy(alpha = if (isDark) 0.08f else 0.04f),
                                    bgBase.copy(alpha = if (isDark) 0.76f else 0.78f),
                                    bgBase,
                                ),
                            ),
                        ),
                )
            }

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .systemBarsPadding()
                    .padding(horizontal = 26.dp, vertical = 20.dp),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                // Top minimal brand header
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Surface(
                        shape = CircleShape,
                        color = topPillBg,
                        border = BorderStroke(1.dp, topPillStroke),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 13.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Image(
                                painter = painterResource(id = R.drawable.jeff_brand_logo),
                                contentDescription = stringResource(R.string.app_name),
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(22.dp)
                                    .clip(CircleShape),
                            )
                            Text(
                                text = "Jeff",
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold,
                                color = primaryText,
                            )
                        }
                    }

                    Surface(
                        shape = CircleShape,
                        color = topBadgeBg,
                        border = BorderStroke(1.dp, topPillStroke),
                    ) {
                        Text(
                            text = if (isFa) "هوش مصنوعی اجرایی" else "Real-World AI",
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium,
                            color = if (isDark) Color(0xFFD0D8E4) else Color(0xFF334155),
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                        )
                    }
                }

                // Bottom editorial content + kinetic capability cue + high-contrast CTA
                Column(
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    AnimatedContent(
                        targetState = cue,
                        transitionSpec = {
                            (fadeIn(tween(420)) + slideInVertically(tween(420)) { it / 3 }) togetherWith
                                (fadeOut(tween(260)) + slideOutVertically(tween(260)) { -it / 3 })
                        },
                        label = "jeff_intro_cue",
                    ) { item ->
                        Column(modifier = Modifier.fillMaxWidth()) {
                            Surface(
                                shape = CircleShape,
                                color = accentBlue.copy(alpha = if (isDark) 0.14f else 0.12f),
                                border = BorderStroke(1.dp, accentBlue.copy(alpha = if (isDark) 0.30f else 0.25f)),
                            ) {
                                Text(
                                    text = if (isFa) item.tagFa else item.tagEn,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = accentBlue,
                                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp),
                                )
                            }

                            Spacer(Modifier.height(14.dp))

                            Text(
                                text = if (isFa) item.titleFa else item.titleEn,
                                fontSize = 31.sp,
                                lineHeight = 39.sp,
                                fontWeight = FontWeight.ExtraBold,
                                color = primaryText,
                            )

                            Spacer(Modifier.height(10.dp))

                            Text(
                                text = if (isFa) item.descFa else item.descEn,
                                fontSize = 15.sp,
                                lineHeight = 23.sp,
                                color = secondaryText,
                            )
                        }
                    }

                    Spacer(Modifier.height(20.dp))

                    JeffSceneProgressBars(
                        count = JEFF_REAL_WORLD_CUES.size,
                        activeIndex = activeCueIdx,
                        modifier = Modifier.fillMaxWidth(0.45f),
                        activeColor = primaryText,
                        inactiveColor = primaryText.copy(alpha = if (isDark) 0.22f else 0.18f),
                    )

                    Spacer(Modifier.height(26.dp))

                    Button(
                        onClick = onLetsGo,
                        shape = CircleShape,
                        colors = ButtonDefaults.buttonColors(
                            containerColor = if (isDark) Color.White else Color(0xFF0F172A),
                            contentColor = if (isDark) Color(0xFF050608) else Color.White,
                        ),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(56.dp),
                    ) {
                        Text(
                            text = stringResource(R.string.jeff_intro_cta),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }

                    Spacer(Modifier.height(10.dp))

                    Text(
                        text = if (isFa) "قدرت‌گرفته از زیرساخت اختصاصی Jeff Lab" else "Powered by Jeff Lab Real-World Models",
                        fontSize = 11.sp,
                        color = footerText,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }
        }
    }
}

@Composable
fun JeffNativeAuthScreen(
    providerRepository: ProviderRepository,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var showIntro by remember { mutableStateOf(true) }
    var tab by remember { mutableStateOf(JeffAuthTab.LOGIN) }
    var fullName by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }
    var birthDate by remember { mutableStateOf("") }
    var referralCode by remember { mutableStateOf("") }
    var termsAccepted by remember { mutableStateOf(false) }
    var otpCode by remember { mutableStateOf("") }
    var otpSent by remember { mutableStateOf(false) }
    var showPassword by remember { mutableStateOf(false) }
    var showConfirmPassword by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var infoMsg by remember { mutableStateOf<String?>(null) }

    if (showIntro) {
        JeffIntroWelcomeView(onLetsGo = { showIntro = false })
        return
    }

    Surface(
        modifier = Modifier.fillMaxSize(),
        color = MaterialTheme.colorScheme.background,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .systemBarsPadding()
                .imePadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp, vertical = 28.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Box(
                modifier = Modifier
                    .size(76.dp)
                    .clip(CircleShape)
                    .border(1.dp, MaterialTheme.colorScheme.outlineVariant, CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                Image(
                    painter = painterResource(id = R.drawable.jeff_brand_logo),
                    contentDescription = stringResource(R.string.app_name),
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .size(76.dp)
                        .clip(CircleShape),
                )
            }

            Spacer(Modifier.height(16.dp))

            Text(
                text = stringResource(R.string.app_name),
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.Bold,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = stringResource(R.string.jeff_auth_subtitle),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
            )

            Spacer(Modifier.height(24.dp))

            if (tab == JeffAuthTab.REGISTER && otpSent) {
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.35f),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(16.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Text(
                            text = stringResource(R.string.jeff_auth_verify_title),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                        )
                        Text(
                            text = stringResource(R.string.jeff_auth_verify_subtitle, email.trim()),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center,
                        )
                    }
                }
            } else if (tab != JeffAuthTab.FORGOT) {
                SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
                    SegmentedButton(
                        selected = tab == JeffAuthTab.LOGIN,
                        onClick = {
                            tab = JeffAuthTab.LOGIN
                            otpSent = false
                            confirmPassword = ""
                            errorMsg = null
                            infoMsg = null
                        },
                        shape = SegmentedButtonDefaults.itemShape(index = 0, count = 2),
                    ) {
                        Text(stringResource(R.string.jeff_auth_tab_login))
                    }
                    SegmentedButton(
                        selected = tab == JeffAuthTab.REGISTER,
                        onClick = {
                            tab = JeffAuthTab.REGISTER
                            otpSent = false
                            confirmPassword = ""
                            errorMsg = null
                            infoMsg = null
                        },
                        shape = SegmentedButtonDefaults.itemShape(index = 1, count = 2),
                    ) {
                        Text(stringResource(R.string.jeff_auth_tab_register))
                    }
                }
            } else {
                Text(
                    text = stringResource(R.string.jeff_auth_tab_forgot),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold,
                )
            }

            Spacer(Modifier.height(20.dp))

            if (tab == JeffAuthTab.REGISTER && !otpSent) {
                OutlinedTextField(
                    value = fullName,
                    onValueChange = { fullName = it; errorMsg = null },
                    label = { Text(stringResource(R.string.jeff_auth_name_label)) },
                    singleLine = true,
                    enabled = !busy && !otpSent,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(Modifier.height(12.dp))
            }

            if (!(tab == JeffAuthTab.REGISTER && otpSent)) {
                OutlinedTextField(
                    value = email,
                    onValueChange = { email = it; errorMsg = null },
                    label = { Text(stringResource(R.string.jeff_auth_email_label)) },
                    singleLine = true,
                    enabled = !busy && !(otpSent && tab != JeffAuthTab.LOGIN),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email),
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
            }

            if (tab == JeffAuthTab.LOGIN || (tab == JeffAuthTab.REGISTER && !otpSent) || (tab == JeffAuthTab.FORGOT && otpSent)) {
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = password,
                    onValueChange = { password = it; errorMsg = null },
                    label = {
                        Text(
                            stringResource(
                                if (tab == JeffAuthTab.FORGOT) R.string.jeff_auth_new_password_label
                                else R.string.jeff_auth_password_label
                            )
                        )
                    },
                    singleLine = true,
                    enabled = !busy && !(tab == JeffAuthTab.REGISTER && otpSent),
                    visualTransformation = if (showPassword) VisualTransformation.None else PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
                    trailingIcon = {
                        IconButton(onClick = { showPassword = !showPassword }) {
                            Icon(
                                imageVector = if (showPassword) Icons.Outlined.VisibilityOff else Icons.Outlined.Visibility,
                                contentDescription = null,
                            )
                        }
                    },
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                )

                if (tab == JeffAuthTab.LOGIN && password.isNotEmpty() && hasInvalidPasswordChars(password)) {
                    Spacer(Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.Cancel,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.error,
                            modifier = Modifier.size(15.dp),
                        )
                        Text(
                            text = stringResource(R.string.jeff_pw_login_keyboard_hint),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.error,
                        )
                    }
                }

                val needsStrengthAndConfirm = (tab == JeffAuthTab.REGISTER && !otpSent) || (tab == JeffAuthTab.FORGOT && otpSent)
                if (needsStrengthAndConfirm) {
                    Spacer(Modifier.height(10.dp))
                    JeffPasswordStrengthCard(password = password)
                    Spacer(Modifier.height(12.dp))
                    OutlinedTextField(
                        value = confirmPassword,
                        onValueChange = { confirmPassword = it; errorMsg = null },
                        label = { Text(stringResource(R.string.jeff_auth_confirm_password_label)) },
                        singleLine = true,
                        enabled = !busy,
                        visualTransformation = if (showConfirmPassword) VisualTransformation.None else PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
                        trailingIcon = {
                            IconButton(onClick = { showConfirmPassword = !showConfirmPassword }) {
                                Icon(
                                    imageVector = if (showConfirmPassword) Icons.Outlined.VisibilityOff else Icons.Outlined.Visibility,
                                    contentDescription = null,
                                )
                            }
                        },
                        isError = confirmPassword.isNotEmpty() && confirmPassword != password,
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    if (confirmPassword.isNotEmpty()) {
                        val matched = confirmPassword == password
                        Spacer(Modifier.height(6.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Icon(
                                imageVector = if (matched) Icons.Outlined.CheckCircle else Icons.Outlined.Cancel,
                                contentDescription = null,
                                tint = if (matched) Color(0xFF4CAF50) else MaterialTheme.colorScheme.error,
                                modifier = Modifier.size(15.dp),
                            )
                            Text(
                                text = stringResource(
                                    if (matched) R.string.jeff_pw_match_ok
                                    else R.string.jeff_auth_err_password_mismatch
                                ),
                                style = MaterialTheme.typography.bodySmall,
                                color = if (matched) Color(0xFF4CAF50) else MaterialTheme.colorScheme.error,
                            )
                        }
                    }
                }
            }

            if (tab == JeffAuthTab.REGISTER && !otpSent) {
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = birthDate,
                    onValueChange = { birthDate = it; errorMsg = null },
                    label = { Text(stringResource(R.string.jeff_auth_birthdate_label)) },
                    singleLine = true,
                    enabled = !busy,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    trailingIcon = {
                        IconButton(
                            onClick = {
                                val cal = Calendar.getInstance()
                                val defaultYear = cal.get(Calendar.YEAR) - 22
                                DatePickerDialog(
                                    context,
                                    { _, y, mZero, dOfMonth ->
                                        birthDate = String.format(
                                            Locale.US,
                                            "%04d-%02d-%02d",
                                            y,
                                            mZero + 1,
                                            dOfMonth,
                                        )
                                        errorMsg = null
                                    },
                                    defaultYear,
                                    cal.get(Calendar.MONTH),
                                    cal.get(Calendar.DAY_OF_MONTH),
                                ).show()
                            },
                            enabled = !busy,
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.CalendarMonth,
                                contentDescription = stringResource(R.string.jeff_auth_birthdate_pick),
                            )
                        }
                    },
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                )

                Spacer(Modifier.height(12.dp))
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.35f),
                    border = BorderStroke(
                        1.dp,
                        if (termsAccepted) MaterialTheme.colorScheme.primary.copy(alpha = 0.55f)
                        else MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.7f),
                    ),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable(enabled = !busy) {
                                termsAccepted = !termsAccepted
                                errorMsg = null
                            }
                            .padding(horizontal = 8.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.Top,
                    ) {
                        Checkbox(
                            checked = termsAccepted,
                            onCheckedChange = { checked ->
                                termsAccepted = checked
                                errorMsg = null
                            },
                            enabled = !busy,
                        )
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .padding(top = 6.dp, end = 6.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp),
                        ) {
                            Text(
                                text = stringResource(R.string.jeff_auth_terms_accept),
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurface,
                            )
                            Text(
                                text = stringResource(R.string.jeff_auth_terms_link),
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.primary,
                                fontWeight = FontWeight.SemiBold,
                                textDecoration = TextDecoration.Underline,
                                modifier = Modifier.clickable {
                                    try {
                                        val intent = android.content.Intent(
                                            android.content.Intent.ACTION_VIEW,
                                            android.net.Uri.parse("https://jefflab.ir/privacy"),
                                        )
                                        context.startActivity(intent)
                                    } catch (_: Exception) {}
                                },
                            )
                        }
                    }
                }


            }

            if (otpSent && tab != JeffAuthTab.LOGIN) {
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = otpCode,
                    onValueChange = { otpCode = it; errorMsg = null },
                    label = { Text(stringResource(R.string.jeff_auth_otp_label)) },
                    singleLine = true,
                    enabled = !busy,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
            }

            if (!errorMsg.isNullOrBlank()) {
                Spacer(Modifier.height(14.dp))
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = MaterialTheme.colorScheme.errorContainer.copy(alpha = 0.45f),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error.copy(alpha = 0.45f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.ErrorOutline,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.error,
                            modifier = Modifier.size(20.dp),
                        )
                        Spacer(Modifier.width(10.dp))
                        Text(
                            text = errorMsg!!,
                            color = MaterialTheme.colorScheme.onErrorContainer,
                            style = MaterialTheme.typography.bodySmall,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }

            if (!infoMsg.isNullOrBlank()) {
                Spacer(Modifier.height(12.dp))
                Text(
                    text = infoMsg!!,
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.bodySmall,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth(),
                )
            }

            Spacer(Modifier.height(20.dp))

            val actionLabel = when {
                tab == JeffAuthTab.LOGIN -> stringResource(R.string.jeff_auth_btn_login)
                tab == JeffAuthTab.REGISTER && !otpSent -> stringResource(R.string.jeff_auth_btn_register)
                tab == JeffAuthTab.REGISTER -> stringResource(R.string.jeff_auth_btn_verify_register)
                tab == JeffAuthTab.FORGOT && !otpSent -> stringResource(R.string.jeff_auth_btn_send_otp)
                else -> stringResource(R.string.jeff_auth_btn_reset_password)
            }

            Button(
                onClick = {
                    errorMsg = null
                    infoMsg = null
                    val cleanEmail = email.trim()
                    if (!cleanEmail.contains("@") || !cleanEmail.contains(".")) {
                        errorMsg = context.getString(R.string.jeff_auth_err_email_invalid)
                        return@Button
                    }
                    if (tab == JeffAuthTab.REGISTER && fullName.trim().length < 2) {
                        errorMsg = context.getString(R.string.jeff_auth_err_name_required)
                        return@Button
                    }
                    if (tab == JeffAuthTab.LOGIN) {
                        if (password.isEmpty()) {
                            errorMsg = context.getString(R.string.jeff_auth_err_password_short)
                            return@Button
                        }
                        if (password.any { it.isWhitespace() }) {
                            errorMsg = context.getString(R.string.jeff_pw_err_space)
                            return@Button
                        }
                        if (password.any { it.code !in 0x21..0x7E }) {
                            errorMsg = context.getString(R.string.jeff_pw_err_non_ascii)
                            return@Button
                        }
                    }
                    if ((tab == JeffAuthTab.REGISTER && !otpSent) || (tab == JeffAuthTab.FORGOT && otpSent)) {
                        val pwErr = validatePasswordError(context, password)
                        if (pwErr != null) {
                            errorMsg = pwErr
                            return@Button
                        }
                        if (password != confirmPassword) {
                            errorMsg = context.getString(R.string.jeff_auth_err_password_mismatch)
                            return@Button
                        }
                    }
                    if (tab == JeffAuthTab.REGISTER && !otpSent && !isValidBirthDateInput(birthDate)) {
                        errorMsg = context.getString(R.string.jeff_auth_err_birthdate_required)
                        return@Button
                    }
                    if (tab == JeffAuthTab.REGISTER && !otpSent && !termsAccepted) {
                        errorMsg = context.getString(R.string.jeff_auth_err_terms_required)
                        return@Button
                    }
                    val cleanOtp = normalizeDigits(otpCode).filter { it.isDigit() }
                    if (otpSent && tab != JeffAuthTab.LOGIN) {
                        if (cleanOtp.isEmpty()) {
                            errorMsg = context.getString(R.string.jeff_auth_err_otp_required)
                            return@Button
                        }
                        if (cleanOtp.length != 6) {
                            errorMsg = context.getString(R.string.jeff_auth_err_otp_length)
                            return@Button
                        }
                    }

                    val cleanBirthDate = normalizeDigits(birthDate)

                    scope.launch {
                        busy = true
                        try {
                            when {
                                tab == JeffAuthTab.LOGIN -> {
                                    val res = JeffLabAuthManager.login(
                                        context = context,
                                        email = cleanEmail,
                                        password = password,
                                        providerRepository = providerRepository,
                                    )
                                    res.onFailure { e ->
                                        errorMsg = localizeJeffError(context, e.message)
                                    }
                                }
                                tab == JeffAuthTab.REGISTER && !otpSent -> {
                                    val res = JeffLabAuthManager.sendSignupOtp(
                                        name = fullName.trim(),
                                        email = cleanEmail,
                                        password = password,
                                        birthDateIso = cleanBirthDate,
                                        referralCode = referralCode.trim().uppercase(Locale.US),
                                    )
                                    res.onSuccess { msg ->
                                        otpSent = true
                                        infoMsg = if (isPersianLocale(context) && !msg.isNullOrBlank()) {
                                            msg
                                        } else {
                                            context.getString(R.string.jeff_auth_otp_sent_msg)
                                        }
                                    }.onFailure { e ->
                                        errorMsg = localizeJeffError(context, e.message)
                                    }
                                }
                                tab == JeffAuthTab.REGISTER -> {
                                    val res = JeffLabAuthManager.verifySignupOtp(
                                        context = context,
                                        email = cleanEmail,
                                        otpCode = cleanOtp,
                                        providerRepository = providerRepository,
                                    )
                                    res.onFailure { e ->
                                        errorMsg = localizeJeffError(context, e.message)
                                    }
                                }
                                tab == JeffAuthTab.FORGOT && !otpSent -> {
                                    val res = JeffLabAuthManager.sendForgotPasswordOtp(email = cleanEmail)
                                    res.onSuccess { msg ->
                                        otpSent = true
                                        infoMsg = if (isPersianLocale(context) && !msg.isNullOrBlank()) {
                                            msg
                                        } else {
                                            context.getString(R.string.jeff_auth_otp_sent_msg)
                                        }
                                    }.onFailure { e ->
                                        errorMsg = localizeJeffError(context, e.message)
                                    }
                                }
                                else -> {
                                    val res = JeffLabAuthManager.resetPassword(
                                        context = context,
                                        email = cleanEmail,
                                        otpCode = cleanOtp,
                                        newPassword = password,
                                        providerRepository = providerRepository,
                                    )
                                    res.onSuccess {
                                        otpSent = false
                                        otpCode = ""
                                        password = ""
                                        confirmPassword = ""
                                        tab = JeffAuthTab.LOGIN
                                        infoMsg = context.getString(R.string.jeff_auth_reset_success_msg)
                                    }.onFailure { e ->
                                        errorMsg = localizeJeffError(context, e.message)
                                    }
                                }
                            }
                        } finally {
                            busy = false
                        }
                    }
                },
                enabled = !busy,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(50.dp),
            ) {
                if (busy) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(20.dp),
                        strokeWidth = 2.2.dp,
                        color = MaterialTheme.colorScheme.onPrimary,
                    )
                } else {
                    Text(actionLabel, fontWeight = FontWeight.SemiBold)
                }
            }

            if (otpSent && tab != JeffAuthTab.LOGIN) {
                Spacer(Modifier.height(10.dp))
                OutlinedButton(
                    onClick = {
                        otpSent = false
                        otpCode = ""
                        errorMsg = null
                        infoMsg = null
                    },
                    enabled = !busy,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(stringResource(R.string.jeff_auth_btn_change_email))
                }
            }

            Spacer(Modifier.height(12.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.Center,
            ) {
                if (tab == JeffAuthTab.LOGIN) {
                    TextButton(
                        onClick = {
                            tab = JeffAuthTab.FORGOT
                            otpSent = false
                            confirmPassword = ""
                            otpCode = ""
                            password = ""
                            errorMsg = null
                            infoMsg = null
                        },
                        enabled = !busy,
                    ) {
                        Text(stringResource(R.string.jeff_auth_forgot_link))
                    }
                } else if (tab == JeffAuthTab.FORGOT) {
                    TextButton(
                        onClick = {
                            tab = JeffAuthTab.LOGIN
                            otpSent = false
                            confirmPassword = ""
                            otpCode = ""
                            errorMsg = null
                            infoMsg = null
                        },
                        enabled = !busy,
                    ) {
                        Text(stringResource(R.string.jeff_auth_back_to_login))
                    }
                }
            }

            if (tab == JeffAuthTab.LOGIN) {
                Spacer(Modifier.height(6.dp))
                Column(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    Text(
                        text = stringResource(R.string.jeff_auth_login_terms_note),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                    )
                    Text(
                        text = stringResource(R.string.jeff_auth_terms_link),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.SemiBold,
                        textDecoration = TextDecoration.Underline,
                        modifier = Modifier.clickable {
                            try {
                                val intent = android.content.Intent(
                                    android.content.Intent.ACTION_VIEW,
                                    android.net.Uri.parse("https://jefflab.ir/privacy"),
                                )
                                context.startActivity(intent)
                            } catch (_: Exception) {}
                        },
                    )
                }
            }
        }
    }
}

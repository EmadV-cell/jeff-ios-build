package ir.jefflab.app.jeff

import android.content.Context
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.ChatBubbleOutline
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Image
import androidx.compose.material.icons.filled.TravelExplore
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import ir.jefflab.app.ui.jeff.JeffI18n

object JeffWelcomeTeaserPrefs {
    private const val PREFS = "jeff_welcome_teaser_v1"
    private const val KEY_DONE = "teaser_completed"

    fun isCompleted(context: Context): Boolean =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_DONE, false)

    fun markCompleted(context: Context) {
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean(KEY_DONE, true).apply()
    }
}

private data class TeaserSlide(
    val icon: ImageVector,
    val title: String,
    val subtitle: String,
    val description: String,
)

@Composable
fun JeffWelcomeTeaserScreen(onFinished: () -> Unit) {
    val context = LocalContext.current
    val isFa = JeffI18n.isPersian(context)
    val slides = remember(isFa) {
        if (isFa) listOf(
            TeaserSlide(Icons.Default.AutoAwesome, "Jeff 4.0", "سلام، به نسل جدید خوش آمدید", "دستیار هوش مصنوعی سریع، یکپارچه و آماده برای کارهای روزمره و پروژه‌های حرفه‌ای."),
            TeaserSlide(Icons.Default.TravelExplore, "پژوهشگر در جیب شما", "Researcher in your pocket", "جستجوی زنده وب، تحقیق عمیق چندمنبعی و جمع‌بندی مستند در چند ثانیه."),
            TeaserSlide(Icons.Default.Image, "ساخت و ویرایش تصویر", "Create & Edit Images", "تصاویر حرفه‌ای بسازید یا عکس‌های خودتان را دقیق ویرایش کنید."),
            TeaserSlide(Icons.Default.GraphicEq, "تولید صدا و ویس", "Voice & Audio", "متن‌ها را با صدای طبیعی تبدیل به پیام صوتی کنید و داخل چت گوش دهید."),
            TeaserSlide(Icons.Default.ChatBubbleOutline, "حالت‌های Chat و Do", "Direct Chat & Full Agent", "به‌صورت پیش‌فرض در Chat سریع گفتگو کنید و هر زمان خواستید در Do از ابزارهای کامل و لینوکس استفاده کنید."),
        ) else listOf(
            TeaserSlide(Icons.Default.AutoAwesome, "Jeff 4.0", "Hello, meet your new workspace", "A fast, unified AI assistant built for everyday answers and serious work."),
            TeaserSlide(Icons.Default.TravelExplore, "Researcher in your pocket", "Live web & deep research", "Search the live web, run multi-source deep research, and get structured reports fast."),
            TeaserSlide(Icons.Default.Image, "Create & Edit Images", "Visual studio in chat", "Generate crisp visuals from text or refine and edit any photo directly in chat."),
            TeaserSlide(Icons.Default.GraphicEq, "Voice & Audio", "Natural speech generation", "Turn ideas and replies into natural audio you can play right inside the conversation."),
            TeaserSlide(Icons.Default.ChatBubbleOutline, "Chat & Do Modes", "Speed by default, power on demand", "Start effortlessly in Chat mode, and switch to Do whenever you need full agent and Linux tools."),
        )
    }

    var idx by remember { mutableIntStateOf(0) }
    val isLast = idx >= slides.lastIndex
    val bgTop = MaterialTheme.colorScheme.background
    val bgBottom = MaterialTheme.colorScheme.surfaceContainerLow

    Surface(modifier = Modifier.fillMaxSize(), color = bgTop) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(Brush.verticalGradient(listOf(bgTop, bgBottom)))
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = 28.dp, vertical = 18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                if (!isLast) {
                    TextButton(onClick = {
                        JeffWelcomeTeaserPrefs.markCompleted(context)
                        onFinished()
                    }) {
                        Text(if (isFa) "رد کردن" else "Skip", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                } else {
                    Spacer(Modifier.height(40.dp))
                }
            }

            Spacer(Modifier.weight(1f))

            AnimatedContent(
                targetState = idx,
                transitionSpec = { fadeIn() togetherWith fadeOut() },
                label = "jeff_teaser_slide",
            ) { page ->
                val s = slides[page]
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(84.dp)
                            .clip(RoundedCornerShape(24.dp))
                            .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f)),
                    ) {
                        Icon(s.icon, contentDescription = null, tint = MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(38.dp))
                    }
                    Text(
                        text = s.title,
                        fontSize = if (page == 0) 40.sp else 28.sp,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onSurface,
                        textAlign = TextAlign.Center,
                        lineHeight = if (page == 0) 44.sp else 34.sp,
                    )
                    Text(
                        text = s.subtitle,
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Medium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                    )
                    Text(
                        text = s.description,
                        fontSize = 14.5.sp,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.78f),
                        textAlign = TextAlign.Center,
                        lineHeight = 22.sp,
                        modifier = Modifier.padding(horizontal = 8.dp),
                    )
                }
            }

            Spacer(Modifier.weight(1f))

            Row(horizontalArrangement = Arrangement.spacedBy(7.dp), modifier = Modifier.padding(bottom = 22.dp)) {
                slides.indices.forEach { dot ->
                    Box(
                        modifier = Modifier
                            .size(width = if (dot == idx) 22.dp else 7.dp, height = 7.dp)
                            .clip(CircleShape)
                            .background(
                                if (dot == idx) MaterialTheme.colorScheme.onSurface
                                else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.22f),
                            ),
                    )
                }
            }

            Button(
                onClick = {
                    if (isLast) {
                        JeffWelcomeTeaserPrefs.markCompleted(context)
                        onFinished()
                    } else {
                        idx++
                    }
                },
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = MaterialTheme.colorScheme.onSurface,
                    contentColor = MaterialTheme.colorScheme.background,
                ),
                modifier = Modifier.fillMaxWidth().height(52.dp),
            ) {
                Text(
                    text = if (isLast) (if (isFa) "ورود به Jeff" else "Continue to Sign In") else (if (isFa) "بعدی" else "Next"),
                    fontSize = 15.sp,
                    fontWeight = FontWeight.SemiBold,
                )
            }
        }
    }
}

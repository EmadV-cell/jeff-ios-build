package ir.jefflab.app.ui.jeff

import ir.jefflab.app.jeff.JeffActiveSubscription
import ir.jefflab.app.jeff.JeffSubPlan
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.foundation.Canvas
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.outlined.AccountBalanceWallet
import androidx.compose.material.icons.outlined.BarChart
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import ir.jefflab.app.R
import ir.jefflab.app.data.repository.ProviderRepository
import ir.jefflab.app.jeff.JeffLabAuthManager
import ir.jefflab.app.jeff.JeffPaymentInvoiceItem
import ir.jefflab.app.jeff.JeffUsageChartData
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.text.NumberFormat
import java.util.Locale
import java.util.UUID
import androidx.compose.material.icons.outlined.AutoAwesome

private enum class ChargeTab { PLANS, USAGE, HISTORY }

private fun formatNumLocalized(isFa: Boolean, value: Long): String {
    val nf = NumberFormat.getIntegerInstance(if (isFa) Locale("fa", "IR") else Locale.US)
    return nf.format(value)
}

private fun formatTomanLabel(isFa: Boolean, value: Long): String {
    val n = formatNumLocalized(isFa, value)
    return if (isFa) "$n تومان" else "$n Toman"
}

private fun formatCompactTokens(tokens: Long): String = when {
    tokens >= 1_000_000L -> String.format(Locale.US, "%.1fM", tokens / 1_000_000.0)
    tokens >= 1_000L -> String.format(Locale.US, "%.1fK", tokens / 1_000.0)
    else -> tokens.toString()
}

private fun toAsciiDigitsOnly(raw: String): String {
    val sb = StringBuilder(raw.length)
    for (ch in raw) {
        val code = ch.code
        when {
            code in 1776..1785 -> sb.append(Char(48 + (code - 1776)))
            code in 1632..1641 -> sb.append(Char(48 + (code - 1632)))
            ch in '0'..'9' -> sb.append(ch)
        }
    }
    return sb.toString()
}

/**
 * Centered floating Charge pill for the home screen bottom FAB bar.
 */
@Composable
fun JeffHomeCenterChargePill(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val auth by JeffLabAuthManager.state.collectAsState()
    val sub = auth.subscription
    val isFa = JeffI18n.isPersian(context)
    val label = if (sub != null && sub.enrolled && !sub.isFree && sub.planKey != "free") {
        if (isFa) sub.titleFa.ifBlank { sub.planKey } else sub.titleEn.ifBlank { sub.planKey.replaceFirstChar { it.uppercase() } }
    } else {
        JeffI18n.t(context, "upgrade")
    }

    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = MaterialTheme.colorScheme.surfaceContainerHigh.copy(alpha = 0.96f),
        border = BorderStroke(1.dp, Color(0xFF38BDF8).copy(alpha = 0.4f)),
        modifier = modifier
            .height(46.dp)
            .shadow(8.dp, CircleShape, ambientColor = Color.Black.copy(alpha = 0.2f)),
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(7.dp),
        ) {
            Icon(
                imageVector = Icons.Outlined.AutoAwesome,
                contentDescription = label,
                tint = Color(0xFF38BDF8),
                modifier = Modifier.size(16.dp),
            )
            Text(
                text = label,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = 1,
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun JeffChargeAccountScreen(
    providerRepository: ProviderRepository? = null,
    onClose: () -> Unit,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val scope = rememberCoroutineScope()
    val isFa = isPersianLocale(context)
    val apiLang = if (isFa) "fa" else "en"

    val auth by JeffLabAuthManager.state.collectAsState()
    val payUi by JeffLabAuthManager.paymentState.collectAsState()

    var activeTab by remember { mutableStateOf(ChargeTab.PLANS) }
    var plansCatalog by remember { mutableStateOf<List<JeffSubPlan>>(emptyList()) }
    var plansLoading by remember { mutableStateOf(true) }
    var plansError by remember { mutableStateOf<String?>(null) }


    var payingTarget by remember { mutableStateOf<String?>(null) }
    var actionError by remember { mutableStateOf<String?>(null) }

    // Usage chart state (1d .. 3y)
    var usageRange by remember { mutableStateOf("30d") }
    var usageData by remember { mutableStateOf<JeffUsageChartData?>(null) }
    var usageLoading by remember { mutableStateOf(false) }
    var usageError by remember { mutableStateOf<String?>(null) }
    var selectedBarIdx by remember { mutableStateOf<Int?>(null) }

    var invoices by remember { mutableStateOf<List<JeffPaymentInvoiceItem>>(emptyList()) }
    var historyLoading by remember { mutableStateOf(false) }
    var reverifyingId by remember { mutableStateOf<String?>(null) }

    fun loadPlansCatalog() {
        scope.launch {
            plansLoading = true
            plansError = null
            JeffLabAuthManager.fetchPlansCatalog(context, apiLang)
                .onSuccess { plansCatalog = it }
                .onFailure { plansError = localizeJeffError(context, it.message) }
            plansLoading = false
        }
    }

    fun launchSubscription(planKey: String) {
        scope.launch {
            actionError = null
            payingTarget = "sub:$planKey"
            JeffLabAuthManager.createSubscriptionOrder(context, planKey)
                .onSuccess { ord ->
                    runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ord.paymentUrl))) }
                }
                .onFailure { actionError = localizeJeffError(context, it.message) }
            payingTarget = null
        }
    }

    fun loadUsage(rangeKey: String = usageRange) {
        scope.launch {
            usageLoading = true
            usageError = null
            selectedBarIdx = null
            val res = JeffLabAuthManager.fetchUsageChart(
                context = context,
                rangeKey = rangeKey,
                lang = apiLang,
            )
            res.onSuccess { data ->
                usageData = data
            }.onFailure { e ->
                usageError = localizeJeffError(context, e.message)
            }
            usageLoading = false
        }
    }

    fun loadHistory() {
        scope.launch {
            historyLoading = true
            val res = JeffLabAuthManager.fetchPaymentHistory(context)
            res.onSuccess { invoices = it }
            historyLoading = false
        }
    }

    LaunchedEffect(Unit) {
        loadPlansCatalog()
        scope.launch { JeffLabAuthManager.fetchSubscriptionStatus(context) }
        loadHistory()
        if (JeffLabAuthManager.getPendingPaymentOrderId(context).isNotBlank()) {
            JeffLabAuthManager.verifyPendingPaymentAndSync(context)
        }
    }

    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                scope.launch {
                    if (JeffLabAuthManager.getPendingPaymentOrderId(context).isNotBlank()) {
                        JeffLabAuthManager.verifyPendingPaymentAndSync(context)
                        loadHistory()
                    } else {
                        JeffLabAuthManager.syncAndProvision(context, providerRepository)
                    }
                }
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(JeffI18n.t(context, "subscription")) },
                navigationIcon = {
                    IconButton(onClick = onClose) {
                        Icon(
                            Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = stringResource(R.string.jeff_back),
                        )
                    }
                },
                actions = {
                    IconButton(
                        onClick = {
                            loadPlansCatalog()
                            scope.launch { JeffLabAuthManager.fetchSubscriptionStatus(context) }
                            if (activeTab == ChargeTab.USAGE) loadUsage(usageRange)
                            loadHistory()
                            scope.launch {
                                JeffLabAuthManager.syncAndProvision(context, providerRepository)
                            }
                        },
                        enabled = !plansLoading && !usageLoading,
                    ) {
                        Icon(
                            Icons.Outlined.Refresh,
                            contentDescription = stringResource(R.string.jeff_wallet_refresh),
                        )
                    }
                },
            )
        },
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Live Payment Verification / Result Banner
            if (payUi.verifying) {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.45f),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                        Text(
                            text = stringResource(R.string.jeff_charge_verifying),
                            style = MaterialTheme.typography.bodySmall,
                        )
                    }
                }
            }

            payUi.latestResult?.let { res ->
                val isOk = res.status == "verified"
                val isCancelled = res.status == "cancelled"
                val isPending = res.status == "pending"
                val accent = when {
                    isOk -> Color(0xFF4CAF50)
                    isCancelled -> Color(0xFFE6B85C)
                    isPending -> MaterialTheme.colorScheme.primary
                    else -> MaterialTheme.colorScheme.error
                }
                val titleRes = when {
                    isOk -> R.string.jeff_charge_verified_title
                    isCancelled -> R.string.jeff_charge_cancelled_title
                    isPending -> R.string.jeff_charge_pending_title
                    else -> R.string.jeff_charge_failed_title
                }
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = accent.copy(alpha = 0.14f),
                    border = BorderStroke(1.dp, accent.copy(alpha = 0.5f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(
                        modifier = Modifier.padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Icon(
                                imageVector = if (isOk) Icons.Outlined.CheckCircle else Icons.Outlined.ErrorOutline,
                                contentDescription = null,
                                tint = accent,
                                modifier = Modifier.size(20.dp),
                            )
                            Text(
                                text = stringResource(titleRes),
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.Bold,
                                color = accent,
                                modifier = Modifier.weight(1f),
                            )
                            TextButton(onClick = { JeffLabAuthManager.clearPaymentBanner() }) {
                                Text(stringResource(R.string.jeff_charge_dismiss))
                            }
                        }
                        Text(
                            text = when {
                                isOk -> if (res.orderId.uppercase().startsWith("JSUB-")) {
                                    if (isFa) "اشتراک ماهانه Jeff 4.0 شما با موفقیت فعال شد! کد پیگیری: ${res.refId ?: res.orderId}"
                                    else "Your Jeff 4.0 monthly subscription is now active! Ref ID: ${res.refId ?: res.orderId}"
                                } else JeffI18n.pick(context, "Subscription updated! Ref ID: ${res.refId ?: res.orderId}", "اشتراک شما با موفقیت بروزرسانی شد! کد پیگیری: ${res.refId ?: res.orderId}")
                                isCancelled -> stringResource(R.string.jeff_charge_cancelled_body)
                                isPending -> stringResource(R.string.jeff_charge_pending_body)
                                else -> stringResource(R.string.jeff_charge_failed_body)
                            },
                            style = MaterialTheme.typography.bodySmall,
                        )
                    }
                }
            }

            // 4-Tab Selector: Plans | Custom | Usage | History
            SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
                val tabs = listOf(
                    ChargeTab.PLANS to R.string.jeff_charge_tab_plans,
                    ChargeTab.USAGE to R.string.jeff_charge_tab_usage,
                    ChargeTab.HISTORY to R.string.jeff_charge_tab_history,
                )
                tabs.forEachIndexed { idx, (tabItem, resId) ->
                    SegmentedButton(
                        selected = activeTab == tabItem,
                        onClick = {
                            activeTab = tabItem
                            actionError = null
                            if (tabItem == ChargeTab.HISTORY) loadHistory()
                            if (tabItem == ChargeTab.USAGE) { scope.launch { JeffLabAuthManager.fetchSubscriptionStatus(context) }; if (usageData == null) loadUsage(usageRange) }
                            if (tabItem == ChargeTab.PLANS && plansCatalog.isEmpty()) loadPlansCatalog()
                        },
                        shape = SegmentedButtonDefaults.itemShape(index = idx, count = tabs.size),
                    ) {
                        Text(
                            text = when (tabItem) {
                                ChargeTab.PLANS -> JeffI18n.t(context, "plans_tab")
                                ChargeTab.USAGE -> JeffI18n.t(context, "usage_tab")
                                ChargeTab.HISTORY -> JeffI18n.t(context, "history_tab")
                            },
                            fontSize = 12.sp,
                            maxLines = 1,
                            softWrap = false,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }

            if (!actionError.isNullOrBlank()) {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = MaterialTheme.colorScheme.errorContainer.copy(alpha = 0.5f),
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.error.copy(alpha = 0.5f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Icon(
                            Icons.Outlined.ErrorOutline,
                            contentDescription = null,
                            tint = MaterialTheme.colorScheme.error,
                            modifier = Modifier.size(18.dp),
                        )
                        Text(
                            text = actionError!!,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onErrorContainer,
                        )
                    }
                }
            }

            when (activeTab) {
                ChargeTab.PLANS -> {
                    if (plansCatalog.isEmpty() && plansLoading) {
                        Box(modifier = Modifier.fillMaxWidth().padding(vertical = 40.dp), contentAlignment = Alignment.Center) {
                            CircularProgressIndicator()
                        }
                    } else if (plansCatalog.isEmpty()) {
                        Column(modifier = Modifier.fillMaxWidth().padding(vertical = 24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text(plansError ?: if (isFa) "خطا در دریافت پلن‌ها." else "Unable to load plans.", textAlign = TextAlign.Center)
                            Button(onClick = { loadPlansCatalog() }) { Text(if (isFa) "تلاش مجدد" else "Retry") }
                        }
                    } else {
                        plansCatalog.forEachIndexed { idx, plan ->
                            val prev = if (idx > 0) plansCatalog[idx - 1] else null
                            JeffSubPlanCard(
                                plan = plan,
                                prevPlan = prev,
                                isFa = isFa,
                                isAuth = auth.authenticated,
                                busy = payingTarget == "sub:${plan.planKey}",
                                enabled = payingTarget == null,
                                onSelect = { launchSubscription(plan.planKey) },
                            )
                        }
                        Text(
                            text = if (isFa) "* سهمیه‌ها بر اساس درصد مصرف در پنجره‌های زمانی متحرک مدیریت می‌شوند و معادل تعداد ثابت پیام، تصویر یا ویدیو نیستند. ظرفیت مؤثر بسته به فشار سرور به‌صورت پویا تنظیم می‌شود."
                            else "* Allowances are tracked as percentages across rolling windows rather than fixed message, image, or video counts. Effective capacity adapts dynamically to task complexity and server load.",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                        )
                    }
                }

                ChargeTab.USAGE -> {
                    auth.subscription?.takeIf { it.enrolled && it.planKey != "admin" }?.let { sub ->
                        JeffSubscriptionUsageCard(
                            sub = sub,
                            isFa = isFa,
                            switching = false,
                            onSwitchMode = {},
                        )
                    }
                    JeffUsageAnalyticsSection(
                        isFa = isFa,
                        activeRange = usageRange,
                        usageData = usageData,
                        loading = usageLoading,
                        error = usageError,
                        selectedBarIdx = selectedBarIdx,
                        onSelectRange = { rk ->
                            usageRange = rk
                            loadUsage(rk)
                        },
                        onSelectBar = { idx ->
                            selectedBarIdx = if (selectedBarIdx == idx) null else idx
                        },
                        onRetry = { loadUsage(usageRange) },
                    )
                }

                ChargeTab.HISTORY -> {
                    if (historyLoading && invoices.isEmpty()) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 36.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            CircularProgressIndicator()
                        }
                    } else if (invoices.isEmpty()) {
                        Text(
                            text = stringResource(R.string.jeff_charge_history_empty),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 32.dp),
                        )
                    } else {
                        invoices.forEach { inv ->
                            val statusColor = when (inv.status) {
                                "verified" -> Color(0xFF4CAF50)
                                "pending" -> Color(0xFFE6B85C)
                                else -> MaterialTheme.colorScheme.error
                            }
                            Card(
                                shape = RoundedCornerShape(14.dp),
                                colors = CardDefaults.cardColors(
                                    containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
                                ),
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Column(
                                    modifier = Modifier.padding(14.dp),
                                    verticalArrangement = Arrangement.spacedBy(6.dp),
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                            Text(
                                                text = inv.orderId,
                                                style = MaterialTheme.typography.labelLarge,
                                                fontWeight = FontWeight.Bold,
                                            )
                                            val isSubInv = inv.orderId.uppercase().startsWith("JSUB-")
                                            Surface(
                                                shape = RoundedCornerShape(999.dp),
                                                color = MaterialTheme.colorScheme.primary.copy(alpha = 0.14f),
                                            ) {
                                                Text(
                                                    text = if (isSubInv) (if (isFa) "اشتراک" else "Plan") else (if (isFa) "کیف پول" else "Wallet"),
                                                    style = MaterialTheme.typography.labelSmall,
                                                    color = MaterialTheme.colorScheme.primary,
                                                    modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp),
                                                )
                                            }
                                        }
                                        Surface(
                                            shape = RoundedCornerShape(6.dp),
                                            color = statusColor.copy(alpha = 0.16f),
                                        ) {
                                            Text(
                                                text = if (isFa && inv.statusLabel.isNotBlank()) {
                                                    inv.statusLabel
                                                } else {
                                                    inv.status.replaceFirstChar { it.uppercase() }
                                                },
                                                style = MaterialTheme.typography.labelSmall,
                                                color = statusColor,
                                                fontWeight = FontWeight.Bold,
                                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                                            )
                                        }
                                    }
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                    ) {
                                        Text(
                                            text = formatTomanLabel(isFa, inv.amountToman),
                                            style = MaterialTheme.typography.bodyMedium,
                                            fontWeight = FontWeight.SemiBold,
                                        )
                                        if (inv.createdAtJalali.isNotBlank()) {
                                            Text(
                                                text = inv.createdAtJalali,
                                                style = MaterialTheme.typography.labelSmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                            )
                                        }
                                    }
                                    inv.refId?.let { ref ->
                                        Text(
                                            text = stringResource(R.string.jeff_charge_ref_id, ref),
                                            style = MaterialTheme.typography.labelSmall,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                                        )
                                    }
                                    if (inv.canReverify) {
                                        OutlinedButton(
                                            onClick = {
                                                scope.launch {
                                                    reverifyingId = inv.orderId
                                                    JeffLabAuthManager.reverifyPayment(context, inv.orderId)
                                                    reverifyingId = null
                                                    loadHistory()
                                                }
                                            },
                                            enabled = reverifyingId == null,
                                            modifier = Modifier.fillMaxWidth(),
                                        ) {
                                            if (reverifyingId == inv.orderId) {
                                                CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                                            } else {
                                                Text(stringResource(R.string.jeff_charge_reverify))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Security Footnote

        }
    }
}

@Composable
private fun JeffUsageAnalyticsSection(
    isFa: Boolean,
    activeRange: String,
    usageData: JeffUsageChartData?,
    loading: Boolean,
    error: String?,
    selectedBarIdx: Int?,
    onSelectRange: (String) -> Unit,
    onSelectBar: (Int) -> Unit,
    onRetry: () -> Unit,
) {
    val ranges = listOf(
        "1d" to R.string.jeff_usage_range_1d,
        "7d" to R.string.jeff_usage_range_7d,
        "30d" to R.string.jeff_usage_range_30d,
        "90d" to R.string.jeff_usage_range_90d,
        "1y" to R.string.jeff_usage_range_1y,
        "3y" to R.string.jeff_usage_range_3y,
    )

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        ranges.forEach { (key, labelRes) ->
            val selected = activeRange == key
            Surface(
                onClick = { onSelectRange(key) },
                shape = RoundedCornerShape(10.dp),
                color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceContainerLow,
                border = BorderStroke(
                    1.dp,
                    if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant,
                ),
            ) {
                Text(
                    text = stringResource(labelRes),
                    color = if (selected) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface,
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                )
            }
        }
    }

    if (loading && usageData == null) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 36.dp),
            contentAlignment = Alignment.Center,
        ) {
            CircularProgressIndicator()
        }
        return
    }

    if (usageData == null) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text(
                text = error ?: stringResource(R.string.jeff_error_network),
                style = MaterialTheme.typography.bodyMedium,
                textAlign = TextAlign.Center,
            )
            Button(onClick = onRetry) {
                Text(stringResource(R.string.jeff_charge_retry))
            }
        }
        return
    }

    val context = androidx.compose.ui.platform.LocalContext.current
    // 3 Summary Metric Cards (percentage-only, no Toman spend leak)
    val totalMForTop = usageData.byModel.sumOf { it.usedToman }.coerceAtLeast(1L)
    val topSharePct = ((usageData.byModel.maxOfOrNull { it.usedToman } ?: 0L) * 100.0 / totalMForTop.toDouble()).toInt().coerceIn(0, 100)
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        UsageMetricCard(
            label = JeffI18n.pick(context, "Models Used", "مدل‌های استفاده‌شده"),
            value = "${usageData.byModel.size}",
            modifier = Modifier.weight(1f),
        )
        UsageMetricCard(
            label = JeffI18n.pick(context, "Top Model", "مدل اصلی"),
            value = "$topSharePct%",
            modifier = Modifier.weight(1f),
        )
        UsageMetricCard(
            label = JeffI18n.pick(context, "Total Share", "سهم کل"),
            value = if (usageData.byModel.isNotEmpty()) "100%" else "0%",
            modifier = Modifier.weight(1f),
        )
    }

    // Interactive Bar Chart Card
    Card(
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier.padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Icon(
                        imageVector = Icons.Outlined.BarChart,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.size(18.dp),
                    )
                    Text(
                        text = stringResource(R.string.jeff_usage_chart_title),
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                    )
                }
                if (loading) {
                    CircularProgressIndicator(modifier = Modifier.size(14.dp), strokeWidth = 2.dp)
                } else {
                    Text(
                        text = stringResource(R.string.jeff_usage_tap_bar_hint),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }

            // Selected Bar Tooltip
            selectedBarIdx?.let { idx ->
                usageData.buckets.getOrNull(idx)?.let { b ->
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.55f),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = b.label,
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                            )
                            Text(
                                text = "${formatTomanLabel(isFa, b.usedToman)} · ${
                                    stringResource(R.string.jeff_usage_reqs_fmt, formatNumLocalized(isFa, b.requests.toLong()))
                                } · ${formatCompactTokens(b.tokens)}",
                                style = MaterialTheme.typography.labelSmall,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                    }
                }
            }

            val buckets = usageData.buckets
            val maxToman = buckets.maxOfOrNull { it.usedToman } ?: 0L
            val maxTokens = buckets.maxOfOrNull { it.tokens } ?: 0L
            val maxReqs = buckets.maxOfOrNull { it.requests } ?: 0
            val hasAnyActivity = maxToman > 0L || maxTokens > 0L || maxReqs > 0

            if (!hasAnyActivity) {
                Text(
                    text = stringResource(R.string.jeff_usage_empty),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 28.dp),
                )
            } else {
                val barAccent = MaterialTheme.colorScheme.primary
                val selectedAccent = Color(0xFFE6B85C)
                val emptyTrack = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.22f)

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(145.dp),
                    horizontalArrangement = Arrangement.spacedBy(if (buckets.size > 20) 2.dp else 4.dp),
                    verticalAlignment = Alignment.Bottom,
                ) {
                    buckets.forEachIndexed { idx, b ->
                        val fraction = when {
                            maxToman > 0L -> (b.usedToman.toFloat() / maxToman.toFloat())
                            maxTokens > 0L -> (b.tokens.toFloat() / maxTokens.toFloat())
                            maxReqs > 0 -> (b.requests.toFloat() / maxReqs.toFloat())
                            else -> 0f
                        }.coerceIn(0f, 1f)
                        val isSel = selectedBarIdx == idx
                        val fillRatio = if (fraction > 0f) maxOf(fraction, 0.06f) else 0.025f
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                                .clickable { onSelectBar(idx) },
                            contentAlignment = Alignment.BottomCenter,
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .fillMaxHeight(fillRatio)
                                    .clip(RoundedCornerShape(topStart = 4.dp, topEnd = 4.dp))
                                    .background(
                                        when {
                                            isSel -> selectedAccent
                                            fraction > 0f -> barAccent
                                            else -> emptyTrack
                                        },
                                    ),
                            )
                        }
                    }
                }

                // X-Axis Start / Mid / End Labels
                if (buckets.size >= 2) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(
                            text = buckets.first().label,
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Text(
                            text = buckets[buckets.size / 2].label,
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Text(
                            text = buckets.last().label,
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }
    }



    // Per-Model Breakdown (percentage-only: usage % + request %)
    if (usageData.byModel.isNotEmpty()) {
        val totalM = usageData.byModel.sumOf { it.usedToman }.coerceAtLeast(1L)
        val totalR = usageData.byModel.sumOf { it.requests }.coerceAtLeast(1)
        Card(
            shape = RoundedCornerShape(16.dp),
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f)),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier.padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = JeffI18n.pick(context, "Usage by Model", "سهم مصرف بر اساس مدل"),
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Bold,
                )
                usageData.byModel.forEach { m ->
                    val ratio = (m.usedToman.toFloat() / totalM.toFloat()).coerceIn(0f, 1f)
                    val usagePct = (ratio * 100f).toInt().coerceIn(0, 100)
                    val reqPct = ((m.requests.toFloat() / totalR.toFloat()) * 100f).toInt().coerceIn(0, 100)
                    val barColor = JeffModelMeta.tint(m.displayName)
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = m.displayName,
                                style = MaterialTheme.typography.bodySmall,
                                fontWeight = FontWeight.SemiBold,
                            )
                            Text(
                                text = JeffI18n.pick(
                                    context,
                                    "$usagePct% usage · $reqPct% reqs",
                                    "$usagePct٪ مصرف · $reqPct٪ درخواست",
                                ),
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        LinearProgressIndicator(
                            progress = { ratio },
                            color = barColor,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(6.dp)
                                .clip(RoundedCornerShape(3.dp)),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun UsageMetricCard(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
) {
    Card(
        shape = RoundedCornerShape(12.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = modifier,
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(
                text = label,
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = value,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = MaterialTheme.colorScheme.primary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun SummaryRow(
    label: String,
    value: String,
    highlight: Boolean = false,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text(
            text = value,
            style = if (highlight) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyMedium,
            fontWeight = if (highlight) FontWeight.ExtraBold else FontWeight.SemiBold,
            color = if (highlight) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface,
        )
    }
}

@Composable
private fun JeffPlanGeometricLogo(planKey: String, isPopular: Boolean) {
    val accent = Color(0xFF38BDF8)
    val ink = MaterialTheme.colorScheme.onSurface
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(42.dp)
            .background(
                color = if (isPopular) accent.copy(alpha = 0.14f) else MaterialTheme.colorScheme.surfaceContainerHigh,
                shape = RoundedCornerShape(12.dp),
            ),
    ) {
        Canvas(modifier = Modifier.size(22.dp)) {
            val w = size.width; val h = size.height; val sw = 1.8.dp.toPx()
            val c = Offset(w / 2f, h / 2f)
            when (planKey) {
                "free" -> {
                    drawCircle(color = ink, radius = w * 0.34f, center = c, style = Stroke(width = sw))
                    drawCircle(color = accent, radius = w * 0.12f, center = c)
                }
                "go" -> {
                    val p1 = Path().apply { moveTo(w * 0.22f, h * 0.72f); lineTo(w * 0.5f, h * 0.44f); lineTo(w * 0.78f, h * 0.72f) }
                    val p2 = Path().apply { moveTo(w * 0.28f, h * 0.46f); lineTo(w * 0.5f, h * 0.24f); lineTo(w * 0.72f, h * 0.46f) }
                    drawPath(p1, color = ink, style = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
                    drawPath(p2, color = accent, style = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
                }
                "plus" -> {
                    drawRoundRect(color = ink, topLeft = Offset(w * 0.12f, h * 0.12f), size = Size(w * 0.76f, h * 0.76f), cornerRadius = CornerRadius(4.dp.toPx()), style = Stroke(width = sw))
                    drawLine(color = ink, start = Offset(w * 0.5f, h * 0.30f), end = Offset(w * 0.5f, h * 0.70f), strokeWidth = sw, cap = StrokeCap.Round)
                    drawLine(color = ink, start = Offset(w * 0.30f, h * 0.5f), end = Offset(w * 0.70f, h * 0.5f), strokeWidth = sw, cap = StrokeCap.Round)
                    drawCircle(color = accent, radius = w * 0.08f, center = c)
                }
                "pro" -> {
                    val hex = Path().apply {
                        moveTo(w * 0.5f, h * 0.08f); lineTo(w * 0.88f, h * 0.29f); lineTo(w * 0.88f, h * 0.71f)
                        lineTo(w * 0.5f, h * 0.92f); lineTo(w * 0.12f, h * 0.71f); lineTo(w * 0.12f, h * 0.29f); close()
                    }
                    drawPath(hex, color = ink, style = Stroke(width = sw, join = StrokeJoin.Round))
                    drawCircle(color = accent, radius = w * 0.12f, center = c)
                }
                else -> {
                    val dia = Path().apply { moveTo(w * 0.5f, h * 0.08f); lineTo(w * 0.92f, h * 0.5f); lineTo(w * 0.5f, h * 0.92f); lineTo(w * 0.08f, h * 0.5f); close() }
                    drawPath(dia, color = ink, style = Stroke(width = sw, join = StrokeJoin.Round))
                    drawRoundRect(color = accent, topLeft = Offset(w * 0.30f, h * 0.30f), size = Size(w * 0.40f, h * 0.40f), cornerRadius = CornerRadius(2.dp.toPx()), style = Stroke(width = sw))
                    drawCircle(color = ink, radius = w * 0.08f, center = c)
                }
            }
        }
    }
}

@Composable
private fun JeffSubPlanCard(
    plan: JeffSubPlan,
    prevPlan: JeffSubPlan?,
    isFa: Boolean,
    isAuth: Boolean,
    busy: Boolean,
    enabled: Boolean,
    onSelect: () -> Unit,
) {
    val context = LocalContext.current
    val accent = Color(0xFF38BDF8)
    val okGreen = Color(0xFF34D399)
    val isCur = isAuth && plan.isCurrent
    val title = if (isFa) plan.titleFa.ifBlank { plan.planKey } else plan.titleEn.ifBlank { plan.planKey.replaceFirstChar { it.uppercase() } }
    val showPrice = if (plan.upgradeDiscountToman > 0L) plan.subtotalToman else plan.priceToman
    val subtitle = if (isFa) plan.subtitleFa else when (plan.planKey) {
        "free" -> "Try Jeff 4.0"
        "go" -> "For everyday chat"
        "plus" -> "For everyday deep work"
        "pro" -> "For all-day work"
        else -> "For your longest tasks"
    }
    fun packShort(pk: String) = when (pk) {
        "jeff-4.0-lite" -> "Lite"
        "jeff-4.0-thund" -> "Thund"
        "jeff-4.0-max" -> "Max"
        "jeff-4.0-ultra" -> "Ultra"
        else -> pk
    }

    Card(
        shape = RoundedCornerShape(16.dp),
        border = when {
            isCur -> BorderStroke(1.5.dp, okGreen.copy(alpha = 0.65f))
            plan.isPopular -> BorderStroke(1.5.dp, accent.copy(alpha = 0.65f))
            plan.planKey == "ultra" -> BorderStroke(1.2.dp, MaterialTheme.colorScheme.onSurface.copy(alpha = 0.28f))
            else -> BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)
        },
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Top) {
                JeffPlanGeometricLogo(planKey = plan.planKey, isPopular = plan.isPopular)
                if (isCur) {
                    Surface(shape = RoundedCornerShape(999.dp), color = okGreen.copy(alpha = 0.16f)) {
                        Text(if (isFa) "فعال" else "Active", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = okGreen, modifier = Modifier.padding(horizontal = 9.dp, vertical = 3.dp))
                    }
                } else if (plan.isPopular) {
                    Surface(shape = RoundedCornerShape(999.dp), color = accent.copy(alpha = 0.16f)) {
                        Text(if (isFa) "پیشنهادی" else "Popular", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = accent, modifier = Modifier.padding(horizontal = 9.dp, vertical = 3.dp))
                    }
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }

            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                if (plan.isFreePlan || plan.priceToman <= 0L) {
                    Text(if (isFa) "رایگان" else "Free", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                    Text(if (isFa) "بازنشانی دوره‌ای خودکار" else "Auto rolling reset", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                } else {
                    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(formatNumLocalized(isFa, showPrice), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                        Text(if (isFa) "تومان / ماه" else "Toman / mo", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    if (plan.upgradeDiscountToman > 0L) {
                        Text(
                            text = if (isFa) "تخفیف ارتقا: -${formatNumLocalized(true, plan.upgradeDiscountToman)} تومان" else "Upgrade credit: -${formatNumLocalized(false, plan.upgradeDiscountToman)} Toman",
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.SemiBold,
                            color = okGreen,
                        )
                    }
                }
            }

            Button(
                onClick = onSelect,
                enabled = enabled && !isCur && !plan.isFreePlan,
                shape = RoundedCornerShape(10.dp),
                modifier = Modifier.fillMaxWidth().height(44.dp),
            ) {
                if (busy) {
                    CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                } else {
                    Text(
                        text = when {
                            isCur -> if (isFa) "پلن فعلی شما" else "Current plan"
                            plan.isFreePlan -> if (isFa) "فعال به‌صورت پیش‌فرض" else "Active by default"
                            plan.upgradeDiscountToman > 0L -> if (isFa) "ارتقا به $title" else "Upgrade to $title"
                            else -> if (isFa) "انتخاب $title" else "Get $title"
                        },
                        fontWeight = FontWeight.Bold,
                    )
                }
            }

            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f))

            if (prevPlan != null) {
                val pName = if (isFa) prevPlan.titleFa else prevPlan.titleEn
                Text(if (isFa) "همه امکانات $pName، به‌علاوه:" else "Everything in $pName, plus:", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
            }
            val bullets = buildList {
                val qLbl = localizeJeffSubPhrase(context, plan.quotaTierLabel)
                if (qLbl.isNotBlank()) add(if (isFa) "$qLbl در پنجره ${plan.windowHours} ساعته و هفتگی*" else "$qLbl every ${plan.windowHours}h & weekly*")
                if (prevPlan == null) {
                    add(if (isFa) "مدل‌ها: ${plan.allowedPacks.joinToString("، ") { packShort(it) }}" else "Models: ${plan.allowedPacks.joinToString(", ") { packShort(it) }}")
                    add(JeffI18n.t(context, "available_platforms"))
                } else {
                    val added = plan.allowedPacks.filter { it !in prevPlan.allowedPacks }
                    if (added.isNotEmpty()) add(if (isFa) "دسترسی به ${added.joinToString("، ") { "Jeff 4.0 ${packShort(it)}" }}" else "Unlocks ${added.joinToString(", ") { "Jeff 4.0 ${packShort(it)}" }}")
                }
                val imgLbl = localizeJeffSubPhrase(context, plan.imageAccess)
                if (imgLbl.isNotBlank() && (prevPlan == null || imgLbl != localizeJeffSubPhrase(context, prevPlan.imageAccess))) {
                    add(if (isFa) "تصویر و ویرایش: $imgLbl" else "Images: $imgLbl")
                }
                if (plan.allowVideo && (prevPlan == null || !prevPlan.allowVideo)) {
                    val vLbl = localizeJeffSubPhrase(context, plan.videoAccess)
                    add(if (isFa) "تولید ویدیو: $vLbl" else "Video generation: $vLbl")
                }
                if (plan.allowAudioVideoInput && (prevPlan == null || !prevPlan.allowAudioVideoInput)) {
                    add(if (isFa) "تحلیل فایل صوتی و ویدیویی" else "Audio & video file analysis")
                }
            }
            bullets.forEach { line ->
                Text("✓  $line", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun JeffSubscriptionUsageCard(
    sub: JeffActiveSubscription,
    isFa: Boolean,
    switching: Boolean = false,
    onSwitchMode: (String) -> Unit = {},
) {
    val context = LocalContext.current
    val pTitle = if (isFa) sub.titleFa.ifBlank { sub.planKey } else sub.titleEn.ifBlank { sub.planKey.replaceFirstChar { it.uppercase() } }
    val stColor = when (sub.state) { "normal" -> Color(0xFF34D399); "light" -> Color(0xFFFBBF24); else -> Color(0xFFF87171) }
    val stText = when (sub.state) {
        "normal" -> if (isFa) "سرعت کامل" else "Full speed"
        "light" -> if (isFa) "حالت سبک موقت" else "Lightweight mode"
        else -> if (isFa) "سقف دوره تکمیل" else "Cap reached"
    }

    Card(
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(pTitle, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleSmall)
                Surface(shape = RoundedCornerShape(999.dp), color = stColor.copy(alpha = 0.16f)) {
                    Text(stText, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = stColor, modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp))
                }
                Spacer(Modifier.weight(1f))
                if (switching) CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
            }

            @Composable
            fun meter(lbl: String, pct: Double, note: String) {
                val c = pct.coerceIn(0.0, 100.0).toFloat() / 100f
                val clr = when { c >= 0.95f -> Color(0xFFF87171); c >= 0.75f -> Color(0xFFFBBF24); else -> Color(0xFF38BDF8) }
                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(lbl, fontSize = 11.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text("${(c * 100).toInt()}%", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                    }
                    LinearProgressIndicator(progress = { c }, color = clr, modifier = Modifier.fillMaxWidth().height(6.dp))
                    if (note.isNotBlank()) Text(note, fontSize = 10.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }

            val pRst = localizeJeffSubPhrase(context, sub.primaryResetInFa)
            val wRst = localizeJeffSubPhrase(context, sub.weeklyResetInFa)
            meter(if (isFa) "پنجره ${sub.primaryHours} ساعته" else "${sub.primaryHours}h window", sub.primaryUsedPct, if (pRst.isNotBlank()) "${if (isFa) "بازنشانی:" else "Resets:"} $pRst${if (sub.primaryResetHHMM.isNotBlank()) " (${sub.primaryResetHHMM})" else ""}" else "")
            meter(if (isFa) "پنجره هفتگی" else "Weekly window", sub.weeklyUsedPct, if (wRst.isNotBlank()) "${if (isFa) "بازنشانی:" else "Resets:"} $wRst" else "")
            meter(if (isFa) "تصویر و ویرایش" else "Images & edits", sub.imageUsedPct, "${if (sub.imageStatus == "available") (if (isFa) "در دسترس" else "Available") else (if (isFa) "محدود موقت" else "Limited")} · ${localizeJeffSubPhrase(context, sub.imageAccessLabel)}")
            meter(if (isFa) "ویدیو" else "Video", if (sub.videoAllowed) sub.videoUsedPct else 100.0, if (sub.videoAllowed) (if (sub.videoStatus == "available") (if (isFa) "در دسترس" else "Available") else (if (isFa) "محدود موقت" else "Limited")) else (if (isFa) "غیرفعال" else "Not included"))
        }
    }
}

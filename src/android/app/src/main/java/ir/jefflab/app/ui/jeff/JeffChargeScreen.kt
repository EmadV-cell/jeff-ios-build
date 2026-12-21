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
import ir.jefflab.app.jeff.JeffPricingPlan
import ir.jefflab.app.jeff.JeffPricingQuote
import ir.jefflab.app.jeff.JeffUsageChartData
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.text.NumberFormat
import java.util.Locale
import java.util.UUID

private enum class ChargeTab { PLANS, CUSTOM, USAGE, HISTORY }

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
    val auth by JeffLabAuthManager.state.collectAsState()
    val w = auth.wallet
    val isAdmin = auth.user?.role?.equals("admin", ignoreCase = true) == true
    val needsTopUp = w != null && !isAdmin && !w.isPaidCustomer && w.balanceToman <= 0L

    val bgColor = if (needsTopUp) Color(0xFFE6B85C) else MaterialTheme.colorScheme.surfaceContainerHigh
    val fgColor = if (needsTopUp) Color(0xFF0D151C) else MaterialTheme.colorScheme.onSurface
    val borderColor = if (needsTopUp) Color(0xFFFFD885) else MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.65f)

    Surface(
        onClick = onClick,
        shape = CircleShape,
        color = bgColor,
        border = BorderStroke(1.dp, borderColor),
        modifier = modifier
            .height(48.dp)
            .shadow(6.dp, CircleShape, ambientColor = Color.Black.copy(alpha = 0.18f)),
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(7.dp),
        ) {
            Icon(
                imageVector = Icons.Outlined.AccountBalanceWallet,
                contentDescription = stringResource(R.string.jeff_charge_title),
                tint = fgColor,
                modifier = Modifier.size(18.dp),
            )
            Text(
                text = stringResource(R.string.jeff_charge_pill_short),
                color = fgColor,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                softWrap = false,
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
    var switchingBilling by remember { mutableStateOf(false) }
    var quote by remember { mutableStateOf<JeffPricingQuote?>(null) }
    var quoteLoading by remember { mutableStateOf(true) }
    var quoteError by remember { mutableStateOf<String?>(null) }

    var customInput by remember { mutableStateOf("") }
    var selectedPresetUsd by remember { mutableStateOf<Double?>(15.0) }
    var customInputTouched by remember { mutableStateOf(false) }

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

    fun loadQuote(toman: Long? = null, usd: Double? = null, syncField: Boolean = false) {
        scope.launch {
            quoteLoading = true
            quoteError = null
            val res = JeffLabAuthManager.fetchPricingQuote(
                context = context,
                toman = toman,
                usd = usd,
                lang = apiLang,
            )
            res.onSuccess { q ->
                quote = q
                if (syncField || customInput.isBlank()) {
                    customInput = q.subtotalToman.toString()
                }
            }.onFailure { e ->
                quoteError = localizeJeffError(context, e.message)
            }
            quoteLoading = false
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

    fun launchPayment(planKey: String? = null, amountToman: Long? = null, targetTag: String) {
        scope.launch {
            actionError = null
            payingTarget = targetTag
            val idemKey = UUID.randomUUID().toString()
            val res = JeffLabAuthManager.createAppPaymentOrder(
                context = context,
                planKey = planKey,
                amountToman = amountToman,
                idempotencyKey = idemKey,
            )
            payingTarget = null
            res.onSuccess { order ->
                runCatching {
                    context.startActivity(
                        Intent(Intent.ACTION_VIEW, Uri.parse(order.paymentUrl))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }.onFailure {
                    actionError = context.getString(R.string.jeff_error_generic)
                }
            }.onFailure { e ->
                actionError = localizeJeffError(context, e.message)
            }
        }
    }

    LaunchedEffect(Unit) {
        loadPlansCatalog()
        scope.launch { JeffLabAuthManager.fetchSubscriptionStatus(context) }
        loadQuote(usd = 15.0, syncField = true)
        loadHistory()
        if (JeffLabAuthManager.getPendingPaymentOrderId(context).isNotBlank()) {
            JeffLabAuthManager.verifyPendingPaymentAndSync(context)
        }
    }

    LaunchedEffect(customInput, customInputTouched) {
        if (!customInputTouched) return@LaunchedEffect
        val parsed = toAsciiDigitsOnly(customInput).toLongOrNull() ?: return@LaunchedEffect
        if (parsed < 50_000L) return@LaunchedEffect
        delay(320)
        loadQuote(toman = parsed, syncField = false)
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
                title = { Text(stringResource(R.string.jeff_charge_title)) },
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
                            loadPlansCatalog()
                            scope.launch { JeffLabAuthManager.fetchSubscriptionStatus(context) }
                            loadQuote(usd = selectedPresetUsd ?: 15.0, syncField = false)
                            if (activeTab == ChargeTab.USAGE) loadUsage(usageRange)
                            loadHistory()
                            scope.launch {
                                JeffLabAuthManager.syncAndProvision(context, providerRepository)
                            }
                        },
                        enabled = !quoteLoading && !usageLoading,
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
            // Current Wallet Summary Strip
            auth.wallet?.let { w ->
                Card(
                    shape = RoundedCornerShape(16.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(
                        modifier = Modifier.padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = formatJeffBalance(context, w),
                                style = MaterialTheme.typography.titleLarge,
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary,
                            )
                            Surface(
                                shape = RoundedCornerShape(8.dp),
                                color = MaterialTheme.colorScheme.primaryContainer,
                            ) {
                                Text(
                                    text = stringResource(R.string.jeff_charge_validity_chip),
                                    style = MaterialTheme.typography.labelSmall,
                                    color = MaterialTheme.colorScheme.onPrimaryContainer,
                                    modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
                                )
                            }
                        }
                        Text(
                            text = stringResource(R.string.jeff_charge_subtitle),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }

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
                                } else stringResource(
                                    R.string.jeff_charge_verified_body,
                                    formatNumLocalized(isFa, res.creditedToman),
                                    res.refId ?: res.orderId,
                                )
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
                    ChargeTab.CUSTOM to R.string.jeff_charge_tab_custom,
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
                                ChargeTab.PLANS -> if (isFa) "اشتراک‌ها" else "Plans"
                                ChargeTab.CUSTOM -> if (isFa) "کیف پول" else "PAYG"
                                ChargeTab.USAGE -> if (isFa) "مصرف" else "Usage"
                                ChargeTab.HISTORY -> if (isFa) "سوابق" else "History"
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

                ChargeTab.CUSTOM -> {
                    val q = quote
                    OutlinedTextField(
                        value = customInput,
                        onValueChange = { raw ->
                            val clean = toAsciiDigitsOnly(raw).take(10)
                            customInput = clean
                            selectedPresetUsd = null
                            customInputTouched = true
                            actionError = null
                        },
                        label = { Text(stringResource(R.string.jeff_charge_custom_label)) },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )

                    if (q != null) {
                        Text(
                            text = stringResource(
                                R.string.jeff_charge_min_hint,
                                formatNumLocalized(isFa, q.minToman),
                            ),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.primary,
                        )

                        val presetRows = listOf(
                            listOf(
                                Triple(3.0, q.presetMin3, R.string.jeff_charge_preset_min),
                                Triple(5.0, q.presetStarter5, R.string.jeff_charge_preset_starter),
                                Triple(15.0, q.presetPro15, R.string.jeff_charge_preset_pro),
                            ),
                            listOf(
                                Triple(25.0, q.presetCustom25, R.string.jeff_charge_preset_special),
                                Triple(35.0, q.presetSuper35, R.string.jeff_charge_preset_super),
                                Triple(70.0, q.presetUltra70, R.string.jeff_charge_preset_ultra),
                            ),
                        )
                        presetRows.forEach { rowItems ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                rowItems.forEach { (usdVal, tomanVal, titleRes) ->
                                    val isSel = selectedPresetUsd == usdVal
                                    Surface(
                                        onClick = {
                                            selectedPresetUsd = usdVal
                                            customInputTouched = false
                                            if (tomanVal > 0L) customInput = tomanVal.toString()
                                            loadQuote(usd = usdVal, syncField = true)
                                        },
                                        shape = RoundedCornerShape(10.dp),
                                        color = if (isSel) {
                                            MaterialTheme.colorScheme.primaryContainer
                                        } else {
                                            MaterialTheme.colorScheme.surfaceContainerLow
                                        },
                                        border = BorderStroke(
                                            1.dp,
                                            if (isSel) MaterialTheme.colorScheme.primary
                                            else MaterialTheme.colorScheme.outlineVariant,
                                        ),
                                        modifier = Modifier.weight(1f),
                                    ) {
                                        Column(
                                            modifier = Modifier.padding(vertical = 8.dp, horizontal = 6.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                        ) {
                                            Text(
                                                text = formatNumLocalized(isFa, tomanVal),
                                                style = MaterialTheme.typography.labelMedium,
                                                fontWeight = FontWeight.Bold,
                                                maxLines = 1,
                                            )
                                            Text(
                                                text = stringResource(titleRes),
                                                style = MaterialTheme.typography.labelSmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                maxLines = 1,
                                            )
                                        }
                                    }
                                }
                            }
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
                                verticalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                SummaryRow(
                                    label = stringResource(R.string.jeff_charge_summary_base),
                                    value = formatTomanLabel(isFa, q.subtotalToman),
                                )
                                SummaryRow(
                                    label = stringResource(R.string.jeff_charge_summary_fee),
                                    value = formatTomanLabel(isFa, q.taxToman),
                                )
                                SummaryRow(
                                    label = stringResource(R.string.jeff_charge_summary_payable),
                                    value = formatTomanLabel(isFa, q.payableToman),
                                )
                                HorizontalDivider()
                                SummaryRow(
                                    label = stringResource(R.string.jeff_charge_summary_credited),
                                    value = "+${formatTomanLabel(isFa, q.creditedToman)}",
                                    highlight = true,
                                )
                                if (q.unlockedTierName.isNotBlank()) {
                                    Text(
                                        text = q.unlockedTierName,
                                        style = MaterialTheme.typography.labelSmall,
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    )
                                }
                            }
                        }

                        Button(
                            onClick = {
                                val entered = toAsciiDigitsOnly(customInput).toLongOrNull() ?: 0L
                                if (entered < q.minToman) {
                                    actionError = context.getString(
                                        R.string.jeff_charge_err_below_min,
                                        formatNumLocalized(isFa, q.minToman),
                                    )
                                } else {
                                    launchPayment(
                                        amountToman = entered,
                                        targetTag = "custom",
                                    )
                                }
                            },
                            enabled = payingTarget == null && !quoteLoading,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(50.dp),
                        ) {
                            if (payingTarget == "custom" || quoteLoading) {
                                CircularProgressIndicator(
                                    modifier = Modifier.size(20.dp),
                                    strokeWidth = 2.dp,
                                    color = MaterialTheme.colorScheme.onPrimary,
                                )
                            } else {
                                Text(
                                    text = stringResource(R.string.jeff_charge_pay_btn),
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }

                        if (q.capacities.isNotEmpty()) {
                            Text(
                                text = stringResource(R.string.jeff_charge_capacities_title),
                                style = MaterialTheme.typography.titleSmall,
                                fontWeight = FontWeight.SemiBold,
                            )
                            q.capacities.forEach { cap ->
                                Card(
                                    shape = RoundedCornerShape(12.dp),
                                    colors = CardDefaults.cardColors(
                                        containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
                                    ),
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Column(
                                        modifier = Modifier.padding(12.dp),
                                        verticalArrangement = Arrangement.spacedBy(4.dp),
                                    ) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            horizontalArrangement = Arrangement.SpaceBetween,
                                            verticalAlignment = Alignment.CenterVertically,
                                        ) {
                                            Text(
                                                text = cap.displayName,
                                                style = MaterialTheme.typography.titleSmall,
                                                fontWeight = FontWeight.Bold,
                                                color = MaterialTheme.colorScheme.primary,
                                            )
                                            Text(
                                                text = "≈ ${formatNumLocalized(isFa, cap.estimatedCount.toLong())} ${cap.shortUnit}",
                                                style = MaterialTheme.typography.labelMedium,
                                                fontWeight = FontWeight.SemiBold,
                                            )
                                        }
                                        if (cap.description.isNotBlank()) {
                                            Text(
                                                text = cap.description,
                                                style = MaterialTheme.typography.bodySmall,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                ChargeTab.USAGE -> {
                    auth.subscription?.takeIf { it.enrolled && it.planKey != "admin" }?.let { sub ->
                        JeffSubscriptionUsageCard(
                            sub = sub,
                            isFa = isFa,
                            switching = switchingBilling,
                            onSwitchMode = { target ->
                                scope.launch {
                                    switchingBilling = true
                                    JeffLabAuthManager.setBillingMode(context, target)
                                        .onFailure { actionError = localizeJeffError(context, it.message) }
                                    switchingBilling = false
                                }
                            },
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

    // 3 Summary Metric Cards
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        UsageMetricCard(
            label = stringResource(R.string.jeff_usage_total_spend),
            value = formatTomanLabel(isFa, usageData.totalToman),
            modifier = Modifier.weight(1.3f),
        )
        UsageMetricCard(
            label = stringResource(R.string.jeff_usage_requests),
            value = formatNumLocalized(isFa, usageData.totalRequests.toLong()),
            modifier = Modifier.weight(0.85f),
        )
        UsageMetricCard(
            label = stringResource(R.string.jeff_usage_tokens),
            value = formatCompactTokens(usageData.totalTokens),
            modifier = Modifier.weight(0.85f),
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



    // Per-Model Breakdown
    if (usageData.byModel.isNotEmpty()) {
        val totalM = usageData.byModel.sumOf { it.usedToman }.coerceAtLeast(1L)
        Card(
            shape = RoundedCornerShape(14.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier.padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = stringResource(R.string.jeff_usage_by_model),
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Bold,
                )
                usageData.byModel.forEach { m ->
                    val ratio = (m.usedToman.toFloat() / totalM.toFloat()).coerceIn(0f, 1f)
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
                                text = "${formatTomanLabel(isFa, m.usedToman)} · ${
                                    stringResource(R.string.jeff_usage_reqs_fmt, formatNumLocalized(isFa, m.requests.toLong()))
                                }",
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        LinearProgressIndicator(
                            progress = { ratio },
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(5.dp)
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
private fun JeffPlanCard(
    plan: JeffPricingPlan,
    isFa: Boolean,
    busy: Boolean,
    enabled: Boolean,
    onSelect: () -> Unit,
) {
    val titleRes = when (plan.planKey) {
        "starter" -> R.string.jeff_charge_plan_starter
        "pro" -> R.string.jeff_charge_plan_pro
        "super" -> R.string.jeff_charge_plan_super
        else -> R.string.jeff_charge_plan_ultra
    }
    Card(
        shape = RoundedCornerShape(16.dp),
        border = if (plan.isPopular) {
            BorderStroke(1.8.dp, MaterialTheme.colorScheme.primary)
        } else {
            BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)
        },
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
        ),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = stringResource(titleRes),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                )
                if (plan.isPopular) {
                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = MaterialTheme.colorScheme.primary,
                    ) {
                        Text(
                            text = stringResource(R.string.jeff_charge_popular),
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.onPrimary,
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                        )
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Bottom,
            ) {
                Text(
                    text = formatTomanLabel(isFa, plan.subtotalToman),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.ExtraBold,
                    color = MaterialTheme.colorScheme.primary,
                )
                Text(
                    text = stringResource(R.string.jeff_charge_concurrency_chip, plan.concurrency),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(
                    text = stringResource(
                        R.string.jeff_charge_est_clear,
                        formatNumLocalized(isFa, plan.clearMessages.toLong()),
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Text(
                    text = stringResource(
                        R.string.jeff_charge_est_deep,
                        formatNumLocalized(isFa, plan.deepTasks.toLong()),
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Text(
                    text = stringResource(
                        R.string.jeff_charge_est_max,
                        formatNumLocalized(isFa, plan.maxAnalyses.toLong()),
                    ),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            Button(
                onClick = onSelect,
                enabled = enabled,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp),
            ) {
                if (busy) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        strokeWidth = 2.dp,
                        color = MaterialTheme.colorScheme.onPrimary,
                    )
                } else {
                    Text(
                        text = stringResource(R.string.jeff_charge_plan_btn),
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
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
                    add(if (isFa) "در دسترس روی ویندوز، اوبونتو و اندروید" else "Available on Windows, Ubuntu & Android")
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
    switching: Boolean,
    onSwitchMode: (String) -> Unit,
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

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf("subscription" to (if (isFa) "اشتراک" else "Subscription"), "payg" to (if (isFa) "کیف پول ۳ ساله" else "3-Year Wallet")).forEach { (mk, lbl) ->
                    val act = sub.billingMode == mk
                    Surface(
                        onClick = { if (!act && !switching) onSwitchMode(mk) },
                        shape = RoundedCornerShape(9.dp),
                        color = if (act) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceContainerHigh,
                        modifier = Modifier.weight(1f),
                    ) {
                        Box(Modifier.padding(vertical = 7.dp), contentAlignment = Alignment.Center) {
                            Text(lbl, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (act) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurface)
                        }
                    }
                }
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

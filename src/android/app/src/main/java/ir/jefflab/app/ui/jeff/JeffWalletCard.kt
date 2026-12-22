package ir.jefflab.app.ui.jeff

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import ir.jefflab.app.data.repository.ProviderRepository
import ir.jefflab.app.jeff.JeffLabAuthManager
import kotlinx.coroutines.launch

@Composable
fun JeffWalletCard(
    providerRepository: ProviderRepository? = null,
    onOpenAccount: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val scope = rememberCoroutineScope()
    val auth by JeffLabAuthManager.state.collectAsState()
    var showSubSheet by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        JeffLabAuthManager.init(context)
        if (JeffLabAuthManager.getSessionToken(context).isNotBlank()) {
            JeffLabAuthManager.syncAndProvision(context, providerRepository)
            JeffLabAuthManager.fetchSubscriptionStatus(context)
        }
    }

    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME && JeffLabAuthManager.getSessionToken(context).isNotBlank()) {
                scope.launch {
                    if (JeffLabAuthManager.getPendingPaymentOrderId(context).isNotBlank()) {
                        JeffLabAuthManager.verifyPendingPaymentAndSync(context)
                    } else {
                        JeffLabAuthManager.syncAndProvision(context, providerRepository)
                    }
                    JeffLabAuthManager.fetchSubscriptionStatus(context)
                }
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    val sub = auth.subscription
    val isFa = JeffI18n.isPersian(context)
    val planName = if (sub != null && sub.enrolled) {
        if (isFa) sub.titleFa.ifBlank { sub.planKey } else sub.titleEn.ifBlank { sub.planKey.replaceFirstChar { it.uppercase() } }
    } else {
        JeffI18n.pick(context, "Free", "رایگان", "مجاني", "Ücretsiz", "Бесплатно", "Gratis", "Gratuit", "Gratis", "免费版", "無料", "무료")
    }
    val isPaid = sub != null && sub.enrolled && !sub.isFree && sub.planKey != "free"
    val badgeColor = if (isPaid) Color(0xFF38BDF8) else Color(0xFF34D399)

    Card(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.45f)),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
    ) {
        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(44.dp)
                        .background(badgeColor.copy(alpha = 0.14f), RoundedCornerShape(13.dp)),
                ) {
                    Icon(Icons.Outlined.AutoAwesome, contentDescription = null, tint = badgeColor, modifier = Modifier.size(22.dp))
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = auth.user?.name?.ifBlank { "Jeff User" } ?: "Jeff User",
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                    )
                    auth.user?.email?.takeIf { it.isNotBlank() }?.let { em ->
                        Text(
                            text = em,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
                IconButton(
                    onClick = {
                        scope.launch {
                            JeffLabAuthManager.syncAndProvision(context, providerRepository)
                            JeffLabAuthManager.fetchSubscriptionStatus(context)
                        }
                    },
                    enabled = !auth.loading,
                ) {
                    if (auth.loading) CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                    else Icon(Icons.Outlined.Refresh, contentDescription = null)
                }
            }

            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.35f))

            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(
                        text = JeffI18n.t(context, "current_plan"),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(text = planName, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
                        Surface(shape = CircleShape, color = badgeColor.copy(alpha = 0.14f)) {
                            Text(
                                text = JeffI18n.t(context, "active"),
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold,
                                color = badgeColor,
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 3.dp),
                            )
                        }
                    }
                }
                Button(
                    onClick = { showSubSheet = true },
                    shape = CircleShape,
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF38BDF8), contentColor = Color(0xFF0B121A)),
                ) {
                    Text(JeffI18n.t(context, "upgrade"), fontWeight = FontWeight.Bold)
                }
            }
        }
    }

    if (showSubSheet) {
        Dialog(
            onDismissRequest = { showSubSheet = false },
            properties = DialogProperties(usePlatformDefaultWidth = false),
        ) {
            JeffChargeAccountScreen(
                providerRepository = providerRepository,
                onClose = { showSubSheet = false },
            )
        }
    }
}

package ir.jefflab.app.ui.jeff

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountBalanceWallet
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import ir.jefflab.app.R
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
    var showChargeSheet by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        JeffLabAuthManager.init(context)
        if (JeffLabAuthManager.getSessionToken(context).isNotBlank()) {
            JeffLabAuthManager.syncAndProvision(context, providerRepository)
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
                }
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    Card(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
        ),
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Outlined.AccountBalanceWallet,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.primary,
                    )
                    Spacer(Modifier.width(8.dp))
                    Column {
                        Text(
                            text = stringResource(R.string.jeff_wallet_title),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.SemiBold,
                        )
                        auth.user?.let { u ->
                            Text(
                                text = u.email.ifBlank { u.name },
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }

                IconButton(
                    onClick = {
                        scope.launch {
                            JeffLabAuthManager.syncAndProvision(context, providerRepository)
                        }
                    },
                    enabled = !auth.loading,
                ) {
                    if (auth.loading) {
                        CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                    } else {
                        Icon(
                            Icons.Outlined.Refresh,
                            contentDescription = stringResource(R.string.jeff_wallet_refresh),
                        )
                    }
                }
            }

            Spacer(Modifier.height(12.dp))

            if (auth.authenticated) {
                val wallet = auth.wallet
                if (wallet != null) {
                    Text(
                        text = formatJeffBalance(context, wallet),
                        style = MaterialTheme.typography.headlineSmall,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.primary,
                    )
                    Spacer(Modifier.height(6.dp))
                    LinearProgressIndicator(
                        progress = { (wallet.energyPercent / 100f).coerceIn(0f, 1f) },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(6.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    val localizedValidity = formatJeffValidity(context, wallet.validityLabel)
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(
                            text = stringResource(R.string.jeff_wallet_energy, wallet.energyPercent),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Text(
                            text = stringResource(R.string.jeff_wallet_concurrency, wallet.allowedConcurrency),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        if (localizedValidity.isNotBlank()) {
                            Text(
                                text = localizedValidity,
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }

                if (auth.models.isNotEmpty()) {
                    Spacer(Modifier.height(12.dp))
                    HorizontalDivider()
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = stringResource(R.string.jeff_wallet_active_models),
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.SemiBold,
                    )
                    Spacer(Modifier.height(6.dp))
                    auth.models.forEach { m ->
                        val ctxStr = m.contextLength?.let {
                            stringResource(R.string.jeff_wallet_ctx_k, it / 1000)
                        } ?: stringResource(R.string.jeff_wallet_ctx_auto)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 3.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text(
                                text = m.name,
                                style = MaterialTheme.typography.bodySmall,
                                fontWeight = FontWeight.Medium,
                            )
                            Text(
                                text = ctxStr,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    }
                }

                Spacer(Modifier.height(14.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Button(
                        onClick = { showChargeSheet = true },
                        modifier = Modifier.weight(1f),
                    ) {
                        Text(stringResource(R.string.jeff_wallet_top_up))
                    }
                    if (onOpenAccount != null) {
                        OutlinedButton(
                            onClick = onOpenAccount,
                            modifier = Modifier.weight(1f),
                        ) {
                            Text(stringResource(R.string.settings_section_llm_providers))
                        }
                    }
                }
            }
        }
    }

    if (showChargeSheet) {
        Dialog(
            onDismissRequest = { showChargeSheet = false },
            properties = DialogProperties(usePlatformDefaultWidth = false),
        ) {
            JeffChargeAccountScreen(
                providerRepository = providerRepository,
                onClose = { showChargeSheet = false },
            )
        }
    }
}

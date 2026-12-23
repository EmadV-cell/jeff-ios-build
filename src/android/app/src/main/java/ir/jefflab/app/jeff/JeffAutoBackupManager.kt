package ir.jefflab.app.jeff

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Restore
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import ir.jefflab.app.backup.BackupExporter
import ir.jefflab.app.backup.BackupImporter
import ir.jefflab.app.backup.BackupPackageReader
import ir.jefflab.app.backup.BackupRunController
import ir.jefflab.app.backup.BackupZip
import ir.jefflab.app.data.db.AppDatabase
import ir.jefflab.app.logging.AppLogger
import ir.jefflab.app.ui.jeff.JeffI18n
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.io.File
import java.text.DateFormat
import java.util.Date

data class JeffDetectedBackup(
    val file: File,
    val displayName: String,
    val sizeBytes: Long,
    val modifiedAtMs: Long,
    val platform: String,
    val createdAtText: String,
    val locationLabelFa: String,
    val locationLabelEn: String,
)

object JeffAutoBackupManager {
    private const val TAG = "JeffAutoBackup"
    private const val PREFS = "jeff_auto_backup_prefs_v1"
    private const val KEY_ENABLED = "auto_backup_enabled"
    private const val KEY_PROMPT_DONE = "first_launch_restore_prompt_done"
    private const val KEY_LAST_BACKUP_MS = "last_auto_backup_ms"
    private const val SHARED_FOLDER_REL = "Documents/JeffLabBackups"
    private const val AUTO_BACKUP_NAME = "JeffLab-AutoBackup.jeffbak"
    private const val MIN_INTERVAL_MS = 5 * 60_000L
    private const val DEBOUNCE_MS = 45_000L

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var scheduledJob: Job? = null
    @Volatile private var backupRunning = false
    @Volatile private var checkedFirstLaunch = false

    private val _detectedBackup = MutableStateFlow<JeffDetectedBackup?>(null)
    val detectedBackup: StateFlow<JeffDetectedBackup?> = _detectedBackup.asStateFlow()

    private val _restoring = MutableStateFlow(false)
    val restoring: StateFlow<Boolean> = _restoring.asStateFlow()

    private val _statusNotice = MutableStateFlow<String?>(null)
    val statusNotice: StateFlow<String?> = _statusNotice.asStateFlow()

    private fun prefs(ctx: Context) = ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_ENABLED, true)

    fun setEnabled(ctx: Context, enabled: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_ENABLED, enabled).apply()
    }

    fun dismissNotice() {
        _statusNotice.value = null
    }

    private fun countSessions(ctx: Context): Int {
        return runCatching {
            val db = AppDatabase.getInstance(ctx.applicationContext).openHelper.readableDatabase
            db.query("SELECT COUNT(*) FROM sessions").use { c ->
                if (c.moveToFirst()) c.getInt(0) else 0
            }
        }.getOrDefault(0)
    }

    fun defaultSharedBackupDir(): File {
        @Suppress("DEPRECATION")
        val docs = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
        return File(docs, "JeffLabBackups")
    }

    fun scheduleAutoBackup(context: Context, immediate: Boolean = false) {
        val appCtx = context.applicationContext
        if (!isEnabled(appCtx)) return
        scheduledJob?.cancel()
        scheduledJob = scope.launch {
            if (!immediate) delay(DEBOUNCE_MS)
            performAutoBackupIfNeeded(appCtx, force = false)
        }
    }

    private suspend fun performAutoBackupIfNeeded(context: Context, force: Boolean) {
        if (!isEnabled(context) || backupRunning || BackupRunController.isRunning.value) return
        val now = System.currentTimeMillis()
        val last = prefs(context).getLong(KEY_LAST_BACKUP_MS, 0L)
        if (!force && (now - last) < MIN_INTERVAL_MS) return
        if (countSessions(context) <= 0) return

        backupRunning = true
        try {
            val db = AppDatabase.getInstance(context)
            val summary = BackupExporter(context, db).export(BackupExporter.Options())
            val pkg = summary.packageFile
            if (pkg.exists() && pkg.length() > 0L) {
                copyToSharedDocuments(context, pkg)
                pruneInternalAutoBackups(BackupExporter.backupsDirectory(context), keepFile = pkg)
                prefs(context).edit().putLong(KEY_LAST_BACKUP_MS, System.currentTimeMillis()).apply()
                AppLogger.info(TAG, "[AutoBackup] saved ${pkg.name} (${pkg.length()} bytes)")
            }
        } catch (t: Throwable) {
            AppLogger.warning(TAG, "[AutoBackup] skipped/failed: ${t.message}")
        } finally {
            backupRunning = false
        }
    }

    private fun pruneInternalAutoBackups(dir: File, keepFile: File) {
        runCatching {
            val files = dir.listFiles { f -> f.isFile && f.name.endsWith(".jeffbak") }?.sortedByDescending { it.lastModified() } ?: return
            files.drop(2).forEach { if (it.absolutePath != keepFile.absolutePath) it.delete() }
        }
    }

    private fun copyToSharedDocuments(context: Context, src: File) {
        // Attempt direct write first (works with MANAGE_EXTERNAL_STORAGE or API <= 28)
        val directOk = runCatching {
            val dir = defaultSharedBackupDir()
            if (!dir.exists()) dir.mkdirs()
            val tmp = File(dir, "$AUTO_BACKUP_NAME.tmp")
            val dst = File(dir, AUTO_BACKUP_NAME)
            src.copyTo(tmp, overwrite = true)
            if (dst.exists()) dst.delete()
            if (!tmp.renameTo(dst)) {
                tmp.copyTo(dst, overwrite = true)
                tmp.delete()
            }
            dst.exists() && dst.length() > 0L
        }.getOrDefault(false)
        if (directOk) return

        // MediaStore fallback on API 29+ (no special permission required for own file)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching {
                val resolver = context.contentResolver
                val collection = MediaStore.Files.getContentUri("external")
                val sel = "${MediaStore.MediaColumns.DISPLAY_NAME}=? AND ${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?"
                resolver.query(collection, arrayOf(MediaStore.MediaColumns._ID), sel, arrayOf(AUTO_BACKUP_NAME, "%Documents/JeffLabBackups%"), null)?.use { c ->
                    while (c.moveToNext()) {
                        val id = c.getLong(0)
                        runCatching { resolver.delete(ContentUris.withAppendedId(collection, id), null, null) }
                    }
                }
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, AUTO_BACKUP_NAME)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/octet-stream")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, "$SHARED_FOLDER_REL/")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = resolver.insert(collection, values) ?: return@runCatching
                resolver.openOutputStream(uri)?.use { out ->
                    src.inputStream().use { input -> input.copyTo(out) }
                }
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            }
        }
    }

    fun checkForFirstLaunchBackup(context: Context) {
        if (checkedFirstLaunch) return
        checkedFirstLaunch = true
        val appCtx = context.applicationContext
        if (prefs(appCtx).getBoolean(KEY_PROMPT_DONE, false)) return

        scope.launch {
            if (countSessions(appCtx) > 0) {
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                return@launch
            }
            val found = findLatestBackup(appCtx)
            if (found != null) {
                _detectedBackup.value = found
            }
        }
    }

    private fun findLatestBackup(context: Context): JeffDetectedBackup? {
        val candidates = mutableListOf<Triple<File, String, String>>()
        runCatching {
            val shared = defaultSharedBackupDir()
            shared.listFiles { f -> f.isFile && f.name.endsWith(".jeffbak") && f.length() > 100L }
                ?.forEach { candidates.add(Triple(it, "پوشه Documents/JeffLabBackups", "Documents/JeffLabBackups folder")) }
        }
        runCatching {
            val internal = BackupExporter.backupsDirectory(context)
            internal.listFiles { f -> f.isFile && f.name.endsWith(".jeffbak") && f.length() > 100L }
                ?.forEach { candidates.add(Triple(it, "حافظه داخلی برنامه", "App internal backups")) }
        }
        val best = candidates.maxByOrNull { it.first.lastModified() } ?: return null
        val file = best.first
        val dateStr = runCatching {
            DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(Date(file.lastModified()))
        }.getOrDefault("")
        var platform = ""
        runCatching {
            val tmpDir = File(context.cacheDir, "auto_bak_peek_${System.currentTimeMillis()}")
            try {
                BackupZip.extract(file, tmpDir) {}
                val root = BackupZip.packageRoot(tmpDir)
                val m = BackupPackageReader(root).readManifest()
                platform = m.app.platform
            } finally {
                runCatching { tmpDir.deleteRecursively() }
            }
        }
        return JeffDetectedBackup(
            file = file,
            displayName = file.name,
            sizeBytes = file.length(),
            modifiedAtMs = file.lastModified(),
            platform = platform,
            createdAtText = dateStr,
            locationLabelFa = best.second,
            locationLabelEn = best.third,
        )
    }

    fun declineRestore(context: Context) {
        val isFa = JeffI18n.isPersian(context)
        prefs(context).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
        _detectedBackup.value = null
        _statusNotice.value = if (isFa) {
            "هر زمان خواستید می‌توانید از مسیر Settings ← Backup & Restore بکاپ قبلی را برگردانی کنید."
        } else {
            "You can restore this backup anytime later from Settings → Backup & Restore."
        }
    }

    fun acceptRestore(context: Context) {
        val info = _detectedBackup.value ?: return
        if (_restoring.value) return
        val appCtx = context.applicationContext
        val isFa = JeffI18n.isPersian(appCtx)
        _restoring.value = true
        scope.launch {
            val tmpDir = File(appCtx.cacheDir, "auto_restore_${System.currentTimeMillis()}")
            try {
                BackupZip.extract(info.file, tmpDir) {}
                val db = AppDatabase.getInstance(appCtx)
                BackupImporter(appCtx, db).import(tmpDir, BackupImporter.Options())
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                _detectedBackup.value = null
                _statusNotice.value = if (isFa) {
                    "بکاپ با موفقیت بازیابی شد."
                } else {
                    "Backup restored successfully."
                }
            } catch (t: Throwable) {
                _statusNotice.value = if (isFa) {
                    "بازیابی خودکار انجام نشد؛ می‌توانید از Settings ← Backup & Restore دوباره تلاش کنید."
                } else {
                    "Restore failed (${t.message ?: "error"}). You can retry from Settings → Backup & Restore."
                }
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                _detectedBackup.value = null
            } finally {
                runCatching { tmpDir.deleteRecursively() }
                _restoring.value = false
            }
        }
    }

    internal fun formatSize(bytes: Long): String {
        val mb = bytes / (1024.0 * 1024.0)
        return if (mb >= 1.0) "%.1f MB".format(mb) else "${maxOf(1L, bytes / 1024L)} KB"
    }
}

@Composable
fun JeffFirstLaunchRestoreOverlay() {
    val context = LocalContext.current
    val isFa = JeffI18n.isPersian(context)
    val backup by JeffAutoBackupManager.detectedBackup.collectAsState()
    val restoring by JeffAutoBackupManager.restoring.collectAsState()
    val notice by JeffAutoBackupManager.statusNotice.collectAsState()

    val found = backup
    if (found != null) {
        Dialog(
            onDismissRequest = {},
            properties = DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false, usePlatformDefaultWidth = false),
        ) {
            Surface(
                shape = RoundedCornerShape(22.dp),
                color = MaterialTheme.colorScheme.surfaceContainerHigh,
                tonalElevation = 8.dp,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp),
            ) {
                Column(modifier = Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Icon(Icons.Default.Restore, contentDescription = null, tint = MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(26.dp))
                        Text(
                            text = if (isFa) "بکاپ قبلی پیدا شد" else "Previous Backup Found",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = MaterialTheme.colorScheme.onSurface,
                        )
                    }
                    Text(
                        text = if (isFa) "یک نسخه پشتیبان روی دستگاه شما شناسایی شد. می‌خواهید اطلاعات قبلی بازیابی شود؟"
                        else "A backup was found on your device. Would you like to restore your previous data?",
                        fontSize = 13.5.sp,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.06f), RoundedCornerShape(12.dp))
                            .padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Text("${if (isFa) "فایل" else "File"}: ${found.displayName}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurface)
                        Text("${if (isFa) "حجم" else "Size"}: ${JeffAutoBackupManager.formatSize(found.sizeBytes)}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurface)
                        if (found.createdAtText.isNotBlank()) {
                            Text("${if (isFa) "تاریخ" else "Date"}: ${found.createdAtText}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurface)
                        }
                        if (found.platform.isNotBlank()) {
                            Text("${if (isFa) "پلتفرم" else "Platform"}: ${found.platform}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurface)
                        }
                        Text(
                            "${if (isFa) "مسیر" else "Location"}: ${if (isFa) found.locationLabelFa else found.locationLabelEn}",
                            fontSize = 12.sp,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(
                            onClick = { JeffAutoBackupManager.declineRestore(context) },
                            enabled = !restoring,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.weight(1f),
                        ) {
                            Text(if (isFa) "خیر" else "Not Now")
                        }
                        Button(
                            onClick = { JeffAutoBackupManager.acceptRestore(context) },
                            enabled = !restoring,
                            shape = RoundedCornerShape(12.dp),
                            modifier = Modifier.weight(1f),
                        ) {
                            if (restoring) {
                                CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                                Spacer(Modifier.width(6.dp))
                            }
                            Text(if (restoring) (if (isFa) "در حال بازیابی..." else "Restoring...") else (if (isFa) "بازگردانی" else "Restore"))
                        }
                    }
                }
            }
        }
    }

    val msg = notice
    if (found == null && !msg.isNullOrBlank()) {
        Dialog(onDismissRequest = { JeffAutoBackupManager.dismissNotice() }) {
            Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh) {
                Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(msg, fontSize = 13.5.sp, color = MaterialTheme.colorScheme.onSurface)
                    Button(
                        onClick = { JeffAutoBackupManager.dismissNotice() },
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(if (isFa) "متوجه شدم" else "OK")
                    }
                }
            }
        }
    }
}

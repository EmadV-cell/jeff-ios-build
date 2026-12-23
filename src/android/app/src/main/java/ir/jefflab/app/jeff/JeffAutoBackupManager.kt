package ir.jefflab.app.jeff

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import ir.jefflab.app.backup.remote.LocalFolderDelivery
import ir.jefflab.app.backup.remote.RcloneRemoteStore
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
    val tempCopyToDelete: Boolean = false,
)

object JeffAutoBackupManager {
    private const val TAG = "JeffAutoBackup"
    private const val PREFS = "jeff_auto_backup_prefs_v1"
    private const val KEY_ENABLED = "auto_backup_enabled"
    private const val KEY_AUTO_RESTORE_ENABLED = "auto_restore_enabled"
    private const val KEY_PROMPT_DONE = "first_launch_restore_prompt_done"
    private const val KEY_LAST_BACKUP_MS = "last_auto_backup_ms"
    private const val KEY_LAST_DEST = "last_auto_backup_dest"
    private const val SHARED_FOLDER_REL = "Documents/JeffLabBackups"
    private const val AUTO_BACKUP_NAME = "JeffLab-AutoBackup.jeffbak"
    private const val MIN_INTERVAL_MS = 5 * 60_000L
    private const val DEBOUNCE_MS = 45_000L

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var scheduledJob: Job? = null
    @Volatile private var backupRunning = false
    @Volatile private var checkedFirstLaunch = false
    @Volatile private var prefsInit = false

    private val _autoBackupEnabled = MutableStateFlow(true)
    val autoBackupEnabled: StateFlow<Boolean> = _autoBackupEnabled.asStateFlow()

    private val _autoRestoreEnabled = MutableStateFlow(true)
    val autoRestoreEnabled: StateFlow<Boolean> = _autoRestoreEnabled.asStateFlow()

    private val _lastBackupSummary = MutableStateFlow("")
    val lastBackupSummary: StateFlow<String> = _lastBackupSummary.asStateFlow()

    private val _checkingBackup = MutableStateFlow(false)
    val checkingBackup: StateFlow<Boolean> = _checkingBackup.asStateFlow()

    private val _detectedBackup = MutableStateFlow<JeffDetectedBackup?>(null)
    val detectedBackup: StateFlow<JeffDetectedBackup?> = _detectedBackup.asStateFlow()

    private val _noBackupFoundPrompt = MutableStateFlow(false)
    val noBackupFoundPrompt: StateFlow<Boolean> = _noBackupFoundPrompt.asStateFlow()

    private val _restoring = MutableStateFlow(false)
    val restoring: StateFlow<Boolean> = _restoring.asStateFlow()

    private val _statusNotice = MutableStateFlow<String?>(null)
    val statusNotice: StateFlow<String?> = _statusNotice.asStateFlow()

    private fun prefs(ctx: Context) = ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun init(ctx: Context) {
        if (prefsInit) return
        prefsInit = true
        val p = prefs(ctx)
        _autoBackupEnabled.value = p.getBoolean(KEY_ENABLED, true)
        _autoRestoreEnabled.value = p.getBoolean(KEY_AUTO_RESTORE_ENABLED, true)
        _lastBackupSummary.value = p.getString(KEY_LAST_DEST, "").orEmpty()
    }

    fun isEnabled(ctx: Context): Boolean { init(ctx); return _autoBackupEnabled.value }

    fun setEnabled(ctx: Context, enabled: Boolean) {
        init(ctx)
        _autoBackupEnabled.value = enabled
        prefs(ctx).edit().putBoolean(KEY_ENABLED, enabled).apply()
    }

    fun setAutoRestoreEnabled(ctx: Context, enabled: Boolean) {
        init(ctx)
        _autoRestoreEnabled.value = enabled
        prefs(ctx).edit().putBoolean(KEY_AUTO_RESTORE_ENABLED, enabled).apply()
    }

    fun dismissNotice() { _statusNotice.value = null }

    fun resetCheckForManualTrigger(ctx: Context) {
        checkedFirstLaunch = false
        prefs(ctx).edit().putBoolean(KEY_PROMPT_DONE, false).apply()
        checkForFirstLaunchBackup(ctx, force = true)
    }

    private fun countSessions(ctx: Context): Int {
        return runCatching {
            val db = AppDatabase.getInstance(ctx.applicationContext).openHelper.readableDatabase
            db.query("SELECT COUNT(*) FROM sessions").use { c -> if (c.moveToFirst()) c.getInt(0) else 0 }
        }.getOrDefault(0)
    }

    fun defaultSharedBackupDir(): File {
        @Suppress("DEPRECATION")
        val docs = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS)
        return File(docs, "JeffLabBackups")
    }

    fun scheduleAutoBackup(context: Context, immediate: Boolean = false, force: Boolean = false) {
        val appCtx = context.applicationContext
        init(appCtx)
        if (!force && !_autoBackupEnabled.value) return
        scheduledJob?.cancel()
        scheduledJob = scope.launch {
            if (!immediate && !force) delay(DEBOUNCE_MS)
            performAutoBackupIfNeeded(appCtx, force = force)
        }
    }

    private suspend fun performAutoBackupIfNeeded(context: Context, force: Boolean) {
        if ((!force && !_autoBackupEnabled.value) || backupRunning || BackupRunController.isRunning.value) return
        val now = System.currentTimeMillis()
        val last = prefs(context).getLong(KEY_LAST_BACKUP_MS, 0L)
        if (!force && (now - last) < MIN_INTERVAL_MS) return
        if (!force && countSessions(context) <= 0) return

        backupRunning = true
        val savedLabels = mutableListOf<String>()
        try {
            val db = AppDatabase.getInstance(context)
            val summary = BackupExporter(context, db).export(BackupExporter.Options())
            val pkg = summary.packageFile
            if (pkg.exists() && pkg.length() > 0L) {
                // 1) Deliver to user's configured custom SAF local folder(s) first
                runCatching {
                    val store = RcloneRemoteStore(context)
                    val localDelivery = LocalFolderDelivery(context)
                    store.enabledRemotes.filter { RcloneRemoteStore.isLocalFolder(it.backend) }.forEach { remote ->
                        val treeUri = remote.params[RcloneRemoteStore.PARAM_TREE_URI].orEmpty()
                        if (treeUri.isNotBlank()) {
                            runCatching {
                                localDelivery.deliver(pkg, treeUri)
                                savedLabels.add(remote.name)
                            }
                        }
                    }
                }
                // 2) Also mirror to persistent public Documents/JeffLabBackups/
                if (copyToSharedDocuments(context, pkg)) {
                    savedLabels.add("Documents/JeffLabBackups")
                }
                pruneInternalAutoBackups(BackupExporter.backupsDirectory(context), keepFile = pkg)
                val tsNow = System.currentTimeMillis()
                val label = if (savedLabels.isEmpty()) "Internal Backups" else savedLabels.joinToString(" · ")
                val summaryStr = "$label (${formatSize(pkg.length())})"
                _lastBackupSummary.value = summaryStr
                prefs(context).edit().putLong(KEY_LAST_BACKUP_MS, tsNow).putString(KEY_LAST_DEST, summaryStr).apply()
                AppLogger.info(TAG, "[AutoBackup] saved to $summaryStr")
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

    private fun copyToSharedDocuments(context: Context, src: File): Boolean {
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
        if (directOk) return true

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return runCatching {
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
                val uri = resolver.insert(collection, values) ?: return@runCatching false
                resolver.openOutputStream(uri)?.use { out -> src.inputStream().use { input -> input.copyTo(out) } }
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                true
            }.getOrDefault(false)
        }
        return false
    }

    fun checkForFirstLaunchBackup(context: Context, force: Boolean = false) {
        val appCtx = context.applicationContext
        init(appCtx)
        if (!force && (!_autoRestoreEnabled.value || checkedFirstLaunch)) return
        if (!force && prefs(appCtx).getBoolean(KEY_PROMPT_DONE, false)) return
        checkedFirstLaunch = true

        scope.launch {
            if (!force && countSessions(appCtx) > 0) {
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                return@launch
            }
            _checkingBackup.value = true
            try {
                delay(450L)
                val found = findLatestBackup(appCtx)
                if (found != null) {
                    _detectedBackup.value = found
                } else {
                    _noBackupFoundPrompt.value = true
                }
            } finally {
                _checkingBackup.value = false
            }
        }
    }

    private fun copyUriToTempBackup(context: Context, uri: Uri, nameHint: String): File? {
        return runCatching {
            val safeName = nameHint.ifBlank { "picked.jeffbak" }.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val dst = File(context.cacheDir, "peek_${System.currentTimeMillis()}_$safeName")
            context.contentResolver.openInputStream(uri)?.use { input ->
                dst.outputStream().use { out -> input.copyTo(out) }
            } ?: return null
            if (dst.exists() && dst.length() > 100L) dst else { dst.delete(); null }
        }.getOrNull()
    }

    private fun findLatestInSafTree(context: Context, treeUriStr: String, folderName: String): JeffDetectedBackup? {
        return runCatching {
            val tree = Uri.parse(treeUriStr)
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val proj = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_SIZE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            )
            var best: Triple<Uri, String, Long>? = null
            context.contentResolver.query(childrenUri, proj, null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val docId = c.getString(0) ?: continue
                    val name = c.getString(1) ?: continue
                    val sz = c.getLong(2)
                    val mod = c.getLong(3)
                    if (name.endsWith(".jeffbak", ignoreCase = true) && sz > 100L) {
                        if (best == null || mod > best!!.third) {
                            best = Triple(DocumentsContract.buildDocumentUriUsingTree(tree, docId), name, mod)
                        }
                    }
                }
            }
            val pick = best ?: return null
            val tmp = copyUriToTempBackup(context, pick.first, pick.second) ?: return null
            buildDetectedFromFile(context, tmp, pick.second, pick.third, "پوشه $folderName", "Folder: $folderName", tempCopy = true)
        }.getOrNull()
    }

    private fun buildDetectedFromFile(
        context: Context,
        file: File,
        displayName: String,
        modifiedMs: Long,
        labelFa: String,
        labelEn: String,
        tempCopy: Boolean = false,
    ): JeffDetectedBackup {
        val dateStr = runCatching { DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(Date(modifiedMs)) }.getOrDefault("")
        var platform = ""
        runCatching {
            val tmpDir = File(context.cacheDir, "auto_bak_peek_${System.currentTimeMillis()}")
            try {
                BackupZip.extract(file, tmpDir)
                val root = BackupZip.packageRoot(tmpDir)
                platform = BackupPackageReader(root).readManifest().app.platform
            } finally {
                runCatching { tmpDir.deleteRecursively() }
            }
        }
        return JeffDetectedBackup(
            file = file, displayName = displayName, sizeBytes = file.length(), modifiedAtMs = modifiedMs,
            platform = platform, createdAtText = dateStr, locationLabelFa = labelFa, locationLabelEn = labelEn,
            tempCopyToDelete = tempCopy,
        )
    }

    private fun findLatestBackup(context: Context): JeffDetectedBackup? {
        val candidates = mutableListOf<JeffDetectedBackup>()
        // 1) Configured SAF custom folders
        runCatching {
            RcloneRemoteStore(context).enabledRemotes.filter { RcloneRemoteStore.isLocalFolder(it.backend) }.forEach { remote ->
                val uriStr = remote.params[RcloneRemoteStore.PARAM_TREE_URI].orEmpty()
                if (uriStr.isNotBlank()) {
                    findLatestInSafTree(context, uriStr, remote.name)?.let { candidates.add(it) }
                }
            }
        }
        // 2) Public Documents/JeffLabBackups
        runCatching {
            defaultSharedBackupDir().listFiles { f -> f.isFile && f.name.endsWith(".jeffbak") && f.length() > 100L }
                ?.forEach { candidates.add(buildDetectedFromFile(context, it, it.name, it.lastModified(), "پوشه Documents/JeffLabBackups", "Documents/JeffLabBackups folder")) }
        }
        // 3) Internal backups
        runCatching {
            BackupExporter.backupsDirectory(context).listFiles { f -> f.isFile && f.name.endsWith(".jeffbak") && f.length() > 100L }
                ?.forEach { candidates.add(buildDetectedFromFile(context, it, it.name, it.lastModified(), "حافظه داخلی برنامه", "App internal backups")) }
        }
        return candidates.maxByOrNull { it.modifiedAtMs }
    }

    fun dismissNoBackupPrompt(context: Context) {
        prefs(context).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
        _noBackupFoundPrompt.value = false
    }

    fun handleManualBackupPicked(context: Context, uri: Uri) {
        val appCtx = context.applicationContext
        val isFa = JeffI18n.isPersian(appCtx)
        _noBackupFoundPrompt.value = false
        _checkingBackup.value = true
        scope.launch {
            try {
                val tmp = copyUriToTempBackup(appCtx, uri, "manual.jeffbak")
                if (tmp == null) {
                    _statusNotice.value = if (isFa) "فایل انتخاب‌شده قابل خواندن نیست." else "Selected backup file could not be read."
                } else {
                    _detectedBackup.value = buildDetectedFromFile(appCtx, tmp, tmp.name, tmp.lastModified(), "فایل انتخاب‌شده", "Selected file", tempCopy = true)
                }
            } finally {
                _checkingBackup.value = false
            }
        }
    }

    fun declineRestore(context: Context) {
        val isFa = JeffI18n.isPersian(context)
        _detectedBackup.value?.let { if (it.tempCopyToDelete) runCatching { it.file.delete() } }
        prefs(context).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
        _detectedBackup.value = null
        _statusNotice.value = if (isFa) {
            "هر زمان خواستید می‌توانید از مسیر Settings ← Backup & Restore بکاپ قبلی را بازیابی کنید."
        } else {
            "You can restore this backup anytime from Settings → Backup & Restore."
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
                BackupZip.extract(info.file, tmpDir)
                val db = AppDatabase.getInstance(appCtx)
                BackupImporter(appCtx, db).import(tmpDir, BackupImporter.Options())
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                _detectedBackup.value = null
                _statusNotice.value = if (isFa) "بکاپ با موفقیت بازیابی شد." else "Backup restored successfully."
            } catch (t: Throwable) {
                _statusNotice.value = if (isFa) {
                    "بازیابی خودکار انجام نشد؛ می‌توانید از Settings ← Backup & Restore دوباره تلاش کنید."
                } else {
                    "Restore failed (${t.message ?: "error"}). You can retry from Settings → Backup & Restore."
                }
                prefs(appCtx).edit().putBoolean(KEY_PROMPT_DONE, true).apply()
                _detectedBackup.value = null
            } finally {
                if (info.tempCopyToDelete) runCatching { info.file.delete() }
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
    val checking by JeffAutoBackupManager.checkingBackup.collectAsState()
    val backup by JeffAutoBackupManager.detectedBackup.collectAsState()
    val noBackup by JeffAutoBackupManager.noBackupFoundPrompt.collectAsState()
    val restoring by JeffAutoBackupManager.restoring.collectAsState()
    val notice by JeffAutoBackupManager.statusNotice.collectAsState()

    val manualPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            JeffAutoBackupManager.handleManualBackupPicked(context, uri)
        }
    }

    if (checking) {
        Dialog(onDismissRequest = {}, properties = DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false)) {
            Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh) {
                Row(
                    modifier = Modifier.padding(horizontal = 22.dp, vertical = 18.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    CircularProgressIndicator(modifier = Modifier.size(22.dp), strokeWidth = 2.5.dp)
                    Text(
                        text = if (isFa) "در حال بررسی بکاپ قبلی..." else "Checking for backup...",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Medium,
                    )
                }
            }
        }
        return
    }

    val found = backup
    if (found != null) {
        Dialog(onDismissRequest = {}, properties = DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false, usePlatformDefaultWidth = false)) {
            Surface(
                shape = RoundedCornerShape(22.dp),
                color = MaterialTheme.colorScheme.surfaceContainerHigh,
                tonalElevation = 8.dp,
                modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp),
            ) {
                Column(modifier = Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Icon(Icons.Default.Restore, contentDescription = null, tint = MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(26.dp))
                        Text(if (isFa) "بکاپ قبلی پیدا شد" else "Previous Backup Found", fontSize = 17.sp, fontWeight = FontWeight.Bold)
                    }
                    Text(
                        if (isFa) "یک نسخه پشتیبان شناسایی شد. می‌خواهید اطلاعات قبلی بازیابی شود؟"
                        else "A backup was found. Would you like to restore your previous data?",
                        fontSize = 13.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Column(
                        modifier = Modifier.fillMaxWidth()
                            .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.06f), RoundedCornerShape(12.dp))
                            .padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Text("${if (isFa) "فایل" else "File"}: ${found.displayName}", fontSize = 12.sp)
                        Text("${if (isFa) "حجم" else "Size"}: ${JeffAutoBackupManager.formatSize(found.sizeBytes)}", fontSize = 12.sp)
                        if (found.createdAtText.isNotBlank()) Text("${if (isFa) "تاریخ" else "Date"}: ${found.createdAtText}", fontSize = 12.sp)
                        if (found.platform.isNotBlank()) Text("${if (isFa) "پلتفرم" else "Platform"}: ${found.platform}", fontSize = 12.sp)
                        Text("${if (isFa) "مسیر" else "Location"}: ${if (isFa) found.locationLabelFa else found.locationLabelEn}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(onClick = { JeffAutoBackupManager.declineRestore(context) }, enabled = !restoring, shape = RoundedCornerShape(12.dp), modifier = Modifier.weight(1f)) {
                            Text(if (isFa) "خیر" else "Not Now")
                        }
                        Button(onClick = { JeffAutoBackupManager.acceptRestore(context) }, enabled = !restoring, shape = RoundedCornerShape(12.dp), modifier = Modifier.weight(1f)) {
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
        return
    }

    if (noBackup) {
        Dialog(onDismissRequest = { JeffAutoBackupManager.dismissNoBackupPrompt(context) }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
            Surface(
                shape = RoundedCornerShape(22.dp),
                color = MaterialTheme.colorScheme.surfaceContainerHigh,
                tonalElevation = 8.dp,
                modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp),
            ) {
                Column(modifier = Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(if (isFa) "بکاپ خودکاری پیدا نشد" else "No Automatic Backup Found", fontSize = 16.5.sp, fontWeight = FontWeight.Bold)
                    Text(
                        if (isFa) "در پوشه پیش‌فرض فایل بکاپی یافت نشد. اگر فایل بکاپ (.jeffbak) دارید می‌توانید همین الان دستی انتخابش کنید یا بعداً از Settings ← Backup & Restore برگردانید."
                        else "No backup was found in the default folder. You can select a .jeffbak file manually now, or restore later from Settings → Backup & Restore.",
                        fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, lineHeight = 19.sp,
                    )
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedButton(onClick = { JeffAutoBackupManager.dismissNoBackupPrompt(context) }, shape = RoundedCornerShape(12.dp), modifier = Modifier.weight(1f)) {
                            Text(if (isFa) "انصراف" else "Cancel")
                        }
                        Button(onClick = { manualPicker.launch(arrayOf("*/*")) }, shape = RoundedCornerShape(12.dp), modifier = Modifier.weight(1f)) {
                            Text(if (isFa) "انتخاب فایل" else "Choose File")
                        }
                    }
                }
            }
        }
        return
    }

    val msg = notice
    if (!msg.isNullOrBlank()) {
        Dialog(onDismissRequest = { JeffAutoBackupManager.dismissNotice() }) {
            Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh) {
                Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(msg, fontSize = 13.5.sp, color = MaterialTheme.colorScheme.onSurface)
                    Button(onClick = { JeffAutoBackupManager.dismissNotice() }, shape = RoundedCornerShape(10.dp), modifier = Modifier.fillMaxWidth()) {
                        Text(if (isFa) "متوجه شدم" else "OK")
                    }
                }
            }
        }
    }
}

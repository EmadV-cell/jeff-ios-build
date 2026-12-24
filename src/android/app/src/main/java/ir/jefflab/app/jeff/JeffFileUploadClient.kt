package ir.jefflab.app.jeff

import android.content.Context
import android.net.Uri
import ir.jefflab.app.ui.chat.InputAttachment
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Call
import okhttp3.MediaType
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.MultipartBody
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import okio.BufferedSink
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

data class JeffUploadedFileResult(
    val fileId: String,
    val bytes: Long,
    val filename: String,
)

class JeffFileUploadException(
    val statusCode: Int,
    override val message: String,
) : Exception(message)

object JeffFileUploadClient {
    const val MAX_VIDEO_BYTES = 128L * 1024L * 1024L
    const val MAX_AUDIO_BYTES = 25L * 1024L * 1024L
    const val MAX_IMAGE_BYTES = 20L * 1024L * 1024L
    const val MAX_DOC_BYTES = 50L * 1024L * 1024L

    val VIDEO_EXTS = setOf("mp4", "mov", "webm", "mkv", "m4v")
    val AUDIO_EXTS = setOf("mp3", "wav", "m4a", "ogg", "aac", "flac")
    val IMAGE_EXTS = setOf("jpg", "jpeg", "png", "webp", "gif", "heic", "heif")
    val DOC_EXTS = setOf("pdf", "docx", "xlsx", "pptx", "txt", "csv", "py", "json", "md", "log")
    val BLOCKED_EXTS = setOf("exe", "dll", "apk", "sh", "bat", "cmd", "msi", "ps1", "vbs", "scr", "jar", "com", "pif", "svg")

    private val ALLOWED_HOSTS = setOf("api.jefflab.ir", "jefflab.ir", "www.jefflab.ir")
    private val FILE_ID_RE = Regex("^file[-_][A-Za-z0-9_-]{4,128}$")

    // Redirects strictly disabled so Authorization: Bearer can never leak to another host
    private val http = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .writeTimeout(300, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .followRedirects(false)
        .followSslRedirects(false)
        .build()

    private val activeCalls = ConcurrentHashMap<String, Call>()

    fun classifyKind(fileName: String, mimeType: String): InputAttachment.Kind {
        val ext = fileName.substringAfterLast('.', "").lowercase()
        val mime = mimeType.lowercase()
        return when {
            mime.startsWith("image/") || ext in IMAGE_EXTS -> InputAttachment.Kind.IMAGE
            mime.startsWith("video/") || ext in VIDEO_EXTS -> InputAttachment.Kind.VIDEO
            mime.startsWith("audio/") || ext in AUDIO_EXTS -> InputAttachment.Kind.AUDIO
            else -> InputAttachment.Kind.DOCUMENT
        }
    }

    fun inferMimeType(fileName: String, rawMime: String?, kind: InputAttachment.Kind): String {
        val rm = rawMime?.trim()?.lowercase().orEmpty()
        if (rm.isNotEmpty() && rm != "application/octet-stream" && rm != "*/*") return rm
        return when (fileName.substringAfterLast('.', "").lowercase()) {
            "mp4", "m4v" -> "video/mp4"
            "mov" -> "video/quicktime"
            "webm" -> "video/webm"
            "mkv" -> "video/x-matroska"
            "mp3" -> "audio/mpeg"
            "wav" -> "audio/wav"
            "m4a" -> "audio/mp4"
            "ogg" -> "audio/ogg"
            "aac" -> "audio/aac"
            "flac" -> "audio/flac"
            "pdf" -> "application/pdf"
            "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
            "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
            "txt", "log", "md" -> "text/plain"
            "csv" -> "text/csv"
            "py" -> "text/x-python"
            "json" -> "application/json"
            "png" -> "image/png"
            "webp" -> "image/webp"
            "gif" -> "image/gif"
            "jpg", "jpeg" -> "image/jpeg"
            else -> when (kind) {
                InputAttachment.Kind.VIDEO -> "video/mp4"
                InputAttachment.Kind.AUDIO -> "audio/mpeg"
                InputAttachment.Kind.IMAGE -> "image/jpeg"
                InputAttachment.Kind.DOCUMENT -> "application/octet-stream"
            }
        }
    }

    fun shouldUploadToJeffFiles(fileName: String, kind: InputAttachment.Kind): Boolean {
        if (kind == InputAttachment.Kind.IMAGE) return false
        if (kind == InputAttachment.Kind.VIDEO || kind == InputAttachment.Kind.AUDIO) return true
        val ext = fileName.substringAfterLast('.', "").lowercase()
        return ext in DOC_EXTS || ext in BLOCKED_EXTS
    }

    fun sanitizeFilename(raw: String): String {
        val base = raw.substringAfterLast('/').substringAfterLast('\\')
        val clean = buildString {
            for (c in base) {
                if (c.code >= 0x20 && c.code != 0x7F && c != '"' && c != '\\' && c != ';' && c != '/') {
                    append(c)
                }
            }
        }.trim()
        if (clean.isEmpty()) return "upload.bin"
        return if (clean.length > 120) clean.take(120) else clean
    }

    private fun allowedEndpoint(baseUrl: String, suffix: String): String? {
        val trimmed = baseUrl.trimEnd('/')
        val root = if (trimmed.endsWith("/v1")) trimmed else "$trimmed/v1"
        val full = "$root$suffix"
        val uri = runCatching { Uri.parse(full) }.getOrNull() ?: return null
        if (uri.scheme?.lowercase() != "https" || uri.host?.lowercase() !in ALLOWED_HOSTS) return null
        return full
    }

    private fun maxBytesForKind(kind: InputAttachment.Kind): Long = when (kind) {
        InputAttachment.Kind.VIDEO -> MAX_VIDEO_BYTES
        InputAttachment.Kind.AUDIO -> MAX_AUDIO_BYTES
        InputAttachment.Kind.IMAGE -> MAX_IMAGE_BYTES
        InputAttachment.Kind.DOCUMENT -> MAX_DOC_BYTES
    }

    private fun isFa(context: Context): Boolean =
        context.resources.configuration.locales[0]?.language?.lowercase() == "fa"

    suspend fun upload(
        context: Context,
        attachment: InputAttachment,
        onProgress: (Float) -> Unit,
    ): JeffUploadedFileResult = withContext(Dispatchers.IO) {
        val fa = isFa(context)
        val creds = JeffLabAuthManager.getUploadCredentialsIfAllowed(context)
            ?: throw JeffFileUploadException(401, if (fa) "لطفاً ابتدا وارد حساب کاربری خود شوید." else "Please sign in first.")
        val endpoint = allowedEndpoint(creds.first, "/files")
            ?: throw JeffFileUploadException(400, if (fa) "آدرس سرور نامعتبر است." else "Invalid server URL.")

        val safeName = sanitizeFilename(attachment.fileName)
        val ext = safeName.substringAfterLast('.', "").lowercase()
        if (ext in BLOCKED_EXTS) {
            throw JeffFileUploadException(415, if (fa) "فرمت فایل انتخاب‌شده پشتیبانی نمی‌شود." else "Unsupported file format.")
        }
        val cap = maxBytesForKind(attachment.kind)
        if (attachment.kind == InputAttachment.Kind.DOCUMENT && ext !in DOC_EXTS) {
            throw JeffFileUploadException(415, if (fa) "فرمت فایل پشتیبانی نمی‌شود." else "Unsupported file format.")
        }
        if (attachment.kind == InputAttachment.Kind.VIDEO && ext.isNotEmpty() && ext !in VIDEO_EXTS) {
            throw JeffFileUploadException(415, if (fa) "فرمت ویدیو پشتیبانی نمی‌شود." else "Unsupported video format.")
        }
        if (attachment.kind == InputAttachment.Kind.AUDIO && ext.isNotEmpty() && ext !in AUDIO_EXTS) {
            throw JeffFileUploadException(415, if (fa) "فرمت صوت پشتیبانی نمی‌شود." else "Unsupported audio format.")
        }

        val tmpDir = File(context.cacheDir, "jeff_upload_tmp").apply { mkdirs() }
        val tmpFile = File(tmpDir, "up_${UUID.randomUUID()}.bin")
        try {
            var copied = 0L
            val opened = context.contentResolver.openInputStream(attachment.uri)
                ?: throw JeffFileUploadException(400, if (fa) "دسترسی به فایل انتخاب‌شده ممکن نیست." else "Cannot read selected file.")
            opened.use { input ->
                tmpFile.outputStream().use { output ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n <= 0) break
                        copied += n
                        if (copied > cap) {
                            val capMb = cap / (1024L * 1024L)
                            throw JeffFileUploadException(
                                413,
                                if (fa) "حجم فایل بیشتر از سقف مجاز ($capMb مگابایت) است." else "File exceeds $capMb MB limit.",
                            )
                        }
                        output.write(buf, 0, n)
                    }
                }
            }
            if (copied <= 0L) {
                throw JeffFileUploadException(400, if (fa) "فایل انتخاب‌شده خالی است." else "Selected file is empty.")
            }

            val mime = inferMimeType(safeName, attachment.mimeType, attachment.kind)
            val fileBody = object : RequestBody() {
                override fun contentType(): MediaType? = mime.toMediaTypeOrNull()
                override fun contentLength(): Long = copied
                override fun writeTo(sink: BufferedSink) {
                    var sent = 0L
                    val buf = ByteArray(64 * 1024)
                    tmpFile.inputStream().use { inp ->
                        while (true) {
                            val read = inp.read(buf)
                            if (read <= 0) break
                            sink.write(buf, 0, read)
                            sent += read
                            onProgress((sent.toFloat() / copied.toFloat()).coerceIn(0f, 0.99f))
                        }
                    }
                }
            }

            val multipart = MultipartBody.Builder()
                .setType(MultipartBody.FORM)
                .addFormDataPart("purpose", "user_data")
                .addFormDataPart("file", safeName, fileBody)
                .build()

            val req = Request.Builder()
                .url(endpoint)
                .header("Authorization", "Bearer ${creds.second}")
                .header("Accept", "application/json")
                .header("Accept-Language", ir.jefflab.app.ui.jeff.JeffI18n.langCode(context))
                .post(multipart)
                .build()

            val call = http.newCall(req)
            activeCalls.put(attachment.id, call)?.cancel()
            try {
                call.execute().use { resp ->
                    val raw = resp.body?.string().orEmpty()
                    val obj = runCatching { JSONObject(raw) }.getOrNull()
                    if (resp.isSuccessful) {
                        val fid = obj?.optString("id", "").orEmpty().trim()
                        if (!FILE_ID_RE.matches(fid)) {
                            throw JeffFileUploadException(502, if (fa) "پاسخ نامعتبر از سرور دریافت شد." else "Invalid server response.")
                        }
                        onProgress(1f)
                        return@withContext JeffUploadedFileResult(
                            fileId = fid,
                            bytes = obj?.optLong("bytes", copied) ?: copied,
                            filename = obj?.optString("filename", safeName).orEmpty().ifBlank { safeName },
                        )
                    }
                    val errObj = obj?.optJSONObject("error")
                    val serverMsg = errObj?.optString("message", "").orEmpty().trim()
                    val errCode = errObj?.optString("code", "").orEmpty().trim()
                    if (resp.code == 401 || errCode.equals("invalid_api_key", ignoreCase = true)) {
                        JeffLabAuthManager.handleSessionExpired(context, serverMsg.ifEmpty { null })
                    }
                    val fallback = when (resp.code) {
                        401 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_auth")
                        402 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_quota")
                        403 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_limit")
                        413 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_file_large")
                        415 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_unsupported")
                        429 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_rate")
                        507 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_storage")
                        502, 503 -> ir.jefflab.app.ui.jeff.JeffI18n.t(context, "err_server")
                        else -> ir.jefflab.app.ui.jeff.JeffI18n.pick(context, "File upload failed (HTTP ${resp.code}).", "آپلود فایل ناموفق بود (کد ${resp.code}).")
                    }
                    val tagged = ir.jefflab.app.ui.jeff.JeffErrorPresenter.encode(resp.code, errCode, serverMsg.ifEmpty { fallback })
                    throw JeffFileUploadException(resp.code, tagged)
                }
            } finally {
                activeCalls.remove(attachment.id, call)
            }
        } finally {
            runCatching { tmpFile.delete() }
        }
    }

    fun cancel(attachmentId: String) {
        activeCalls.remove(attachmentId)?.cancel()
    }

    fun deleteRemoteFileAsync(context: Context, fileId: String) {
        if (!FILE_ID_RE.matches(fileId)) return
        val creds = JeffLabAuthManager.getUploadCredentialsIfAllowed(context) ?: return
        val endpoint = allowedEndpoint(creds.first, "/files/$fileId") ?: return
        val req = Request.Builder()
            .url(endpoint)
            .header("Authorization", "Bearer ${creds.second}")
            .delete()
            .build()
        http.newCall(req).enqueue(object : okhttp3.Callback {
            override fun onFailure(call: Call, e: java.io.IOException) = Unit
            override fun onResponse(call: Call, response: okhttp3.Response) { response.close() }
        })
    }
}

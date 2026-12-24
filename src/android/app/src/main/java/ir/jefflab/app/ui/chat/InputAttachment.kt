package ir.jefflab.app.ui.chat

import android.net.Uri
import java.util.UUID

data class InputAttachment(
    val id: String = UUID.randomUUID().toString(),
    val fileName: String,
    val uri: Uri,
    val mimeType: String,
    val kind: Kind,
    val uploadState: UploadState = UploadState.NONE,
    val uploadProgress: Float = 0f,
    val fileId: String? = null,
    val fileSizeBytes: Long = 0L,
    val uploadError: String? = null,
) {
    enum class Kind { IMAGE, VIDEO, AUDIO, DOCUMENT }
    enum class UploadState { NONE, UPLOADING, UPLOADED, FAILED }

    val isImage: Boolean get() = kind == Kind.IMAGE
    val isVideo: Boolean get() = kind == Kind.VIDEO
    val isAudio: Boolean get() = kind == Kind.AUDIO
}

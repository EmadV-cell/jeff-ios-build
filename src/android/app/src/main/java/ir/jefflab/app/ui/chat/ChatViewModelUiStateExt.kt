package ir.jefflab.app.ui.chat

// [T-android-split-chat] Small UI-state toggle methods extracted from
// ChatViewModel as extension functions (verbatim): tool-detail sheet,
// browser sheet, memory sheet, attachment list. The 4 backing state fields
// were flipped private->internal. No logic change.

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.compose.foundation.lazy.LazyListState
import ir.jefflab.app.agent.Level
import ir.jefflab.app.agent.ToolLoopDetector
import ir.jefflab.app.browser.BrowserActionInput
import ir.jefflab.app.browser.BrowserTabPool
import ir.jefflab.app.data.db.MessageEntity
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Compress
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Psychology
import androidx.compose.material.icons.outlined.Build
import androidx.compose.material.icons.outlined.Extension
import ir.jefflab.app.data.BPETokenizer
import ir.jefflab.app.data.ContextOffload
import ir.jefflab.app.data.ContextPolicy
import ir.jefflab.app.logging.AppLogger
import ir.jefflab.app.data.FileMentionIndex
import ir.jefflab.app.data.db.CompactMarkerEntity
import ir.jefflab.app.data.model.AgentContentPart
import ir.jefflab.app.data.model.AgentToolDefinition
import ir.jefflab.app.data.model.LLMMessage
import ir.jefflab.app.data.model.LLMModel
import ir.jefflab.app.data.model.LLMStreamChunk
import ir.jefflab.app.data.model.LLMUsage
import ir.jefflab.app.data.model.ModelGroup
import ir.jefflab.app.data.model.ThinkingLevel
import ir.jefflab.app.R
import ir.jefflab.app.data.repository.ChatRepository
import ir.jefflab.app.data.repository.MemoryRepository
import ir.jefflab.app.data.repository.ProviderRepository
import ir.jefflab.app.provider.ImageBudget
import ir.jefflab.app.provider.LLMProvider
import ir.jefflab.app.provider.ProviderFactory
import ir.jefflab.app.sandbox.ExecutionCoordinator
import ir.jefflab.app.terminal.JeffLabOpenUrlBroker
import ir.jefflab.app.terminal.JeffLabUrlMarker
import ir.jefflab.app.tools.AgentTools
import ir.jefflab.app.tools.FileEditTool
import ir.jefflab.app.tools.FileReadTool
import ir.jefflab.app.tools.FileWriteTool
import ir.jefflab.app.tools.MemoryTools
import ir.jefflab.app.tools.ReadImageTool
import ir.jefflab.app.tools.ToolExecutionResult
import ir.jefflab.app.offload.OffloadPermissionManager
import ir.jefflab.app.service.SessionActivityTracker
import ir.jefflab.app.service.SessionConcurrencyManager
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.yield
import org.json.JSONObject
import java.io.ByteArrayOutputStream

internal fun ChatViewModel.openToolDetail(toolBlockId: String) {
    _selectedToolDetailId.value = toolBlockId
}

internal fun ChatViewModel.closeToolDetail() {
    _selectedToolDetailId.value = null
}

internal fun ChatViewModel.toggleBrowserSheet() {
    val opening = !_showBrowserSheet.value
    if (opening) browserTabPool.ensureTabForUI()
    _showBrowserSheet.value = opening
}

internal fun ChatViewModel.dismissBrowserSheet() {
    _showBrowserSheet.value = false
}

/**
 * Open the session browser sheet, focused on the tab whose URL matches
 * [url]. If no pool tab currently has that URL, a new tab is created and
 * loaded. Used by the tool-call preview's globe button so the agent's
 * existing browser_use page is reused when available instead of spawning
 * a duplicate tab.
 */
internal fun ChatViewModel.openBrowserSheetForUrl(url: String) {
    if (url.isBlank()) {
        browserTabPool.ensureTabForUI()
    } else {
        browserTabPool.selectOrCreateTabForURL(url)
    }
    _showBrowserSheet.value = true
}

internal fun ChatViewModel.toggleMemorySheet() {
    _showMemorySheet.value = !_showMemorySheet.value
}

internal fun ChatViewModel.dismissMemorySheet() {
    _showMemorySheet.value = false
}

internal fun ChatViewModel.addAttachment(attachment: InputAttachment) {
    _attachments.value = _attachments.value + attachment
    startJeffFileUploadIfNeeded(attachment)
}

internal fun ChatViewModel.updateAttachmentState(id: String, transform: (InputAttachment) -> InputAttachment) {
    _attachments.value = _attachments.value.map { if (it.id == id) transform(it) else it }
}

internal fun ChatViewModel.startJeffFileUploadIfNeeded(attachment: InputAttachment) {
    if (!ir.jefflab.app.jeff.JeffFileUploadClient.shouldUploadToJeffFiles(attachment.fileName, attachment.kind)) return
    val ctx = this.context
    if (ir.jefflab.app.jeff.JeffLabAuthManager.getUploadCredentialsIfAllowed(ctx) == null) return
    val activeProvId = activeProviderInstanceIdOrNull()
    if (activeProvId != null && activeProvId != ir.jefflab.app.jeff.JEFF_PROVIDER_ID) return
    updateAttachmentState(attachment.id) {
        it.copy(
            uploadState = InputAttachment.UploadState.UPLOADING,
            uploadProgress = 0.01f,
            uploadError = null,
            fileId = null,
        )
    }
    viewModelScope.launch {
        try {
            val res = ir.jefflab.app.jeff.JeffFileUploadClient.upload(ctx, attachment) { prog ->
                viewModelScope.launch {
                    updateAttachmentState(attachment.id) { cur ->
                        if (cur.uploadState == InputAttachment.UploadState.UPLOADING) cur.copy(uploadProgress = prog) else cur
                    }
                }
            }
            updateAttachmentState(attachment.id) { cur ->
                cur.copy(
                    uploadState = InputAttachment.UploadState.UPLOADED,
                    uploadProgress = 1f,
                    fileId = res.fileId,
                    fileSizeBytes = if (res.bytes > 0L) res.bytes else cur.fileSizeBytes,
                    uploadError = null,
                )
            }
        } catch (_: CancellationException) {
            // Cancelled by user removing chip or ViewModel clear
        } catch (e: Exception) {
            val rawMsg = e.message.orEmpty()
            val info = ir.jefflab.app.ui.jeff.JeffErrorPresenter.present(ctx, rawMsg)
            val msg = info.message
            updateAttachmentState(attachment.id) { cur ->
                cur.copy(
                    uploadState = InputAttachment.UploadState.FAILED,
                    uploadProgress = 0f,
                    uploadError = msg,
                )
            }
            android.widget.Toast.makeText(ctx, msg, android.widget.Toast.LENGTH_LONG).show()
        }
    }
}

internal fun ChatViewModel.retryAttachmentUpload(id: String) {
    val att = _attachments.value.firstOrNull { it.id == id } ?: return
    startJeffFileUploadIfNeeded(att)
}

internal fun ChatViewModel.removeAttachment(id: String) {
    val existing = _attachments.value.firstOrNull { it.id == id }
    ir.jefflab.app.jeff.JeffFileUploadClient.cancel(id)
    existing?.fileId?.takeIf { it.isNotBlank() }?.let { fid ->
        runCatching { ir.jefflab.app.jeff.JeffFileUploadClient.deleteRemoteFileAsync(this.context, fid) }
    }
    _attachments.value = _attachments.value.filter { it.id != id }
}

internal fun ChatViewModel.clearAttachments() {
    _attachments.value = emptyList()
}

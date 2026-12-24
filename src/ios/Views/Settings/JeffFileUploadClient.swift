//
//  JeffFileUploadClient.swift
//  JeffLab - Streaming secure uploader for POST /v1/files & DELETE /v1/files/{id}
//

import Foundation
import UniformTypeIdentifiers

enum JeffFileUploadError: LocalizedError {
    case unsupportedType(String)
    case tooLarge(String)
    case notAuthenticated
    case invalidEndpoint
    case serverError(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unsupportedType(let msg), .tooLarge(let msg), .serverError(_, let msg):
            return msg
        case .notAuthenticated:
            return JeffL10n.isPersian ? "لطفاً ابتدا وارد حساب کاربری خود شوید." : "Please sign in to upload files."
        case .invalidEndpoint:
            return JeffL10n.isPersian ? "آدرس سرور نامعتبر است." : "Invalid upload server endpoint."
        case .invalidResponse:
            return JeffL10n.isPersian ? "پاسخ نامعتبر از سرور دریافت شد." : "Invalid response from server."
        }
    }
}

struct JeffUploadedFileResult: Sendable {
    let fileId: String
    let bytes: Int
    let filename: String
}

final class JeffFileUploadClient: NSObject, URLSessionTaskDelegate, URLSessionDataDelegate, @unchecked Sendable {
    static let shared = JeffFileUploadClient()

    static let maxVideoBytes: Int64 = 128 * 1024 * 1024
    static let maxAudioBytes: Int64 = 25 * 1024 * 1024
    static let maxImageBytes: Int64 = 20 * 1024 * 1024
    static let maxDocBytes: Int64 = 50 * 1024 * 1024

    static let videoExts: Set<String> = ["mp4", "mov", "webm", "mkv", "m4v"]
    static let audioExts: Set<String> = ["mp3", "wav", "m4a", "ogg", "aac", "flac"]
    static let imageExts: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "heic", "heif"]
    static let docExts: Set<String> = ["pdf", "docx", "xlsx", "pptx", "txt", "csv", "py", "json", "md", "log"]
    static let blockedExts: Set<String> = ["exe", "dll", "apk", "sh", "bat", "cmd", "msi", "ps1", "vbs", "scr", "jar", "com", "pif", "svg"]

    private static let allowedHosts: Set<String> = ["api.jefflab.ir", "jefflab.ir", "www.jefflab.ir"]
    private static let fileIdRegex = try! NSRegularExpression(pattern: "^file[-_][A-Za-z0-9_-]{4,128}$")

    private let lock = NSLock()
    private var session: URLSession!
    private var activeTasks: [UUID: URLSessionUploadTask] = [:]
    private var taskToAttachment: [Int: UUID] = [:]
    private var progressCallbacks: [Int: (Double) -> Void] = [:]
    private var responseBuffers: [Int: Data] = [:]
    private var tempBodyFiles: [Int: URL] = [:]
    private var continuations: [Int: CheckedContinuation<JeffUploadedFileResult, Error>] = [:]

    private override init() {
        super.init()
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 60
        cfg.timeoutIntervalForResource = 600
        cfg.waitsForConnectivity = true
        self.session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }

    static func classifyKind(fileName: String, contentType: UTType? = nil) -> InputAttachment.Kind {
        let ext = (fileName as NSString).pathExtension.lowercased()
        if imageExts.contains(ext) || contentType?.conforms(to: .image) == true { return .image }
        if videoExts.contains(ext) || contentType?.conforms(to: .movie) == true || contentType?.conforms(to: .video) == true { return .video }
        if audioExts.contains(ext) || contentType?.conforms(to: .audio) == true { return .audio }
        return .document
    }

    static func shouldUploadToJeffFiles(fileName: String, kind: InputAttachment.Kind) -> Bool {
        if kind == .image { return false }
        let ext = (fileName as NSString).pathExtension.lowercased()
        if kind == .video || kind == .audio { return true }
        return docExts.contains(ext) || blockedExts.contains(ext)
    }

    static func inferMimeType(fileName: String, kind: InputAttachment.Kind? = nil) -> String {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "mp4", "m4v": return "video/mp4"
        case "mov": return "video/quicktime"
        case "webm": return "video/webm"
        case "mkv": return "video/x-matroska"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "m4a": return "audio/mp4"
        case "ogg": return "audio/ogg"
        case "aac": return "audio/aac"
        case "flac": return "audio/flac"
        case "pdf": return "application/pdf"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xlsx": return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case "pptx": return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        case "txt", "log", "md": return "text/plain"
        case "csv": return "text/csv"
        case "py": return "text/x-python"
        case "json": return "application/json"
        case "png": return "image/png"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "jpg", "jpeg": return "image/jpeg"
        default:
            if let ut = UTType(filenameExtension: ext), let m = ut.preferredMIMEType { return m }
            if kind == .video { return "video/mp4" }
            if kind == .audio { return "audio/mpeg" }
            return "application/octet-stream"
        }
    }

    static func sanitizeFilename(_ raw: String) -> String {
        let base = (raw as NSString).lastPathComponent
        let cleaned = base.unicodeScalars.filter { scalar in
            let v = scalar.value
            return v >= 0x20 && v != 0x7F && v != 0x22 && v != 0x5C && v != 0x3B && v != 0x2F
        }
        let s = String(String.UnicodeScalarView(cleaned)).trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "upload.bin" }
        return s.count > 120 ? String(s.prefix(120)) : s
    }

    static func validateForUpload(fileURL: URL, fileName: String, kind: InputAttachment.Kind) throws -> Int64 {
        let ext = (fileName as NSString).pathExtension.lowercased()
        if blockedExts.contains(ext) {
            throw JeffFileUploadError.unsupportedType(
                JeffL10n.isPersian ? "فرمت فایل انتخاب‌شده پشتیبانی نمی‌شود." : "This file format is not supported."
            )
        }
        let attrSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.int64Value
        let resSize = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        let fsz: Int64 = attrSize ?? resSize ?? 0
        if fsz <= 0 {
            throw JeffFileUploadError.unsupportedType(
                JeffL10n.isPersian ? "فایل انتخاب‌شده خالی یا غیرقابل خواندن است." : "Selected file is empty or unreadable."
            )
        }
        switch kind {
        case .video:
            if !videoExts.contains(ext) && !ext.isEmpty {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت ویدیو پشتیبانی نمی‌شود (mp4, mov, webm, mkv)." : "Unsupported video format."
                )
            }
            if fsz > maxVideoBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای ویدیو ۱۲۸ مگابایت است." : "Maximum video size is 128 MB."
                )
            }
        case .audio:
            if !audioExts.contains(ext) && !ext.isEmpty {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت صوت پشتیبانی نمی‌شود (mp3, wav, m4a, ogg, aac, flac)." : "Unsupported audio format."
                )
            }
            if fsz > maxAudioBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای فایل صوتی ۲۵ مگابایت است." : "Maximum audio size is 25 MB."
                )
            }
        case .image:
            if fsz > maxImageBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای تصویر ۲۰ مگابایت است." : "Maximum image size is 20 MB."
                )
            }
        case .document:
            if !docExts.contains(ext) {
                throw JeffFileUploadError.unsupportedType(
                    JeffL10n.isPersian ? "فرمت فایل پشتیبانی نمی‌شود." : "Unsupported file format."
                )
            }
            if fsz > maxDocBytes {
                throw JeffFileUploadError.tooLarge(
                    JeffL10n.isPersian ? "حداکثر حجم مجاز برای سند ۵۰ مگابایت است." : "Maximum document size is 50 MB."
                )
            }
        }
        return fsz
    }

    private static func allowedEndpointURL(baseUrl: String, pathSuffix: String) -> URL? {
        let trimmed = baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl
        let root = trimmed.hasSuffix("/v1") ? trimmed : "\(trimmed)/v1"
        guard let url = URL(string: "\(root)\(pathSuffix)"),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              allowedHosts.contains(host) else {
            return nil
        }
        return url
    }

    private static func isValidFileId(_ fid: String) -> Bool {
        let range = NSRange(location: 0, length: fid.utf16.count)
        return fileIdRegex.firstMatch(in: fid, options: [], range: range) != nil
    }

    private static func buildStreamingMultipartFile(
        sourceURL: URL,
        safeName: String,
        mimeType: String,
        boundary: String
    ) throws -> URL {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("jeff_up_\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: tempURL.path, contents: nil, attributes: nil)
        let outHandle = try FileHandle(forWritingTo: tempURL)
        defer { try? outHandle.close() }

        var head = Data()
        head.append("--\(boundary)\r\n".data(using: .utf8)!)
        head.append("Content-Disposition: form-data; name=\"purpose\"\r\n\r\nuser_data\r\n".data(using: .utf8)!)
        head.append("--\(boundary)\r\n".data(using: .utf8)!)
        head.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\n".data(using: .utf8)!)
        head.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        try outHandle.write(contentsOf: head)

        let inHandle = try FileHandle(forReadingFrom: sourceURL)
        defer { try? inHandle.close() }
        let chunkSize = 256 * 1024
        while true {
            let chunk: Data? = autoreleasepool { () -> Data? in
                try? inHandle.read(upToCount: chunkSize)
            }
            guard let data = chunk, !data.isEmpty else { break }
            try outHandle.write(contentsOf: data)
        }

        let tail = "\r\n--\(boundary)--\r\n".data(using: .utf8)!
        try outHandle.write(contentsOf: tail)
        return tempURL
    }

    func upload(
        attachmentId: UUID,
        fileURL: URL,
        fileName: String,
        kind: InputAttachment.Kind,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> JeffUploadedFileResult {
        guard let creds = JeffLabAuthManager.uploadCredentialsIfAllowed() else {
            throw JeffFileUploadError.notAuthenticated
        }
        guard let endpoint = Self.allowedEndpointURL(baseUrl: creds.baseUrl, pathSuffix: "/files") else {
            throw JeffFileUploadError.invalidEndpoint
        }
        _ = try Self.validateForUpload(fileURL: fileURL, fileName: fileName, kind: kind)
        let safeName = Self.sanitizeFilename(fileName)
        let mime = Self.inferMimeType(fileName: safeName, kind: kind)
        let boundary = "JeffLab-\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"

        let bodyFileURL = try await Task.detached(priority: .utility) {
            try Self.buildStreamingMultipartFile(
                sourceURL: fileURL, safeName: safeName, mimeType: mime, boundary: boundary
            )
        }.value

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(creds.apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(JeffLabUserAgent.default, forHTTPHeaderField: "User-Agent")

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { cont in
                let task = self.session.uploadTask(with: req, fromFile: bodyFileURL)
                let tid = task.taskIdentifier
                self.lock.lock()
                if let prev = self.activeTasks[attachmentId] {
                    prev.cancel()
                }
                self.activeTasks[attachmentId] = task
                self.taskToAttachment[tid] = attachmentId
                self.progressCallbacks[tid] = onProgress
                self.responseBuffers[tid] = Data()
                self.tempBodyFiles[tid] = bodyFileURL
                self.continuations[tid] = cont
                self.lock.unlock()
                task.resume()
            }
        } onCancel: {
            self.cancel(attachmentId: attachmentId)
        }
    }

    func cancel(attachmentId: UUID) {
        lock.lock()
        let task = activeTasks.removeValue(forKey: attachmentId)
        lock.unlock()
        task?.cancel()
    }

    func deleteRemoteFile(fileId: String) {
        guard Self.isValidFileId(fileId),
              let creds = JeffLabAuthManager.uploadCredentialsIfAllowed(),
              let endpoint = Self.allowedEndpointURL(baseUrl: creds.baseUrl, pathSuffix: "/files/\(fileId)") else {
            return
        }
        var req = URLRequest(url: endpoint)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(creds.apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue(JeffLabUserAgent.default, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { _, _, _ in }.resume()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let ratio = max(0.0, min(0.99, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
        lock.lock()
        let cb = progressCallbacks[task.taskIdentifier]
        lock.unlock()
        cb?(ratio)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        responseBuffers[dataTask.taskIdentifier, default: Data()].append(data)
        lock.unlock()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let tid = task.taskIdentifier
        lock.lock()
        let attId = taskToAttachment.removeValue(forKey: tid)
        if let attId, activeTasks[attId]?.taskIdentifier == tid {
            activeTasks.removeValue(forKey: attId)
        }
        let cb = progressCallbacks.removeValue(forKey: tid)
        let data = responseBuffers.removeValue(forKey: tid) ?? Data()
        let tmpURL = tempBodyFiles.removeValue(forKey: tid)
        let cont = continuations.removeValue(forKey: tid)
        lock.unlock()

        if let tmpURL {
            try? FileManager.default.removeItem(at: tmpURL)
        }
        guard let cont else { return }
        if let error {
            cont.resume(throwing: error)
            return
        }
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let jsonObj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if (200...299).contains(status) {
            let rawId = (jsonObj?["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard Self.isValidFileId(rawId) else {
                cont.resume(throwing: JeffFileUploadError.invalidResponse)
                return
            }
            let bytes = (jsonObj?["bytes"] as? Int) ?? 0
            let fn = (jsonObj?["filename"] as? String) ?? ""
            cb?(1.0)
            cont.resume(returning: JeffUploadedFileResult(fileId: rawId, bytes: bytes, filename: fn))
        } else {
            let errObj = jsonObj?["error"] as? [String: Any]
            let serverMsg = (errObj?["message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback: String = {
                switch status {
                case 401: return JeffL10n.isPersian ? "احراز هویت نامعتبر است. دوباره وارد شوید." : "Unauthorized. Please sign in again."
                case 402: return JeffL10n.isPersian ? "اعتبار حساب شما کافی نیست." : "Insufficient credit."
                case 403: return JeffL10n.isPersian ? "این قابلیت در پلن فعلی شما فعال نیست." : "This feature requires a higher plan."
                case 413: return JeffL10n.isPersian ? "حجم فایل بیش از سقف مجاز است." : "File exceeds the maximum allowed size."
                case 415: return JeffL10n.isPersian ? "فرمت فایل پشتیبانی نمی‌شود." : "Unsupported file format."
                case 429: return JeffL10n.isPersian ? "تعداد درخواست‌ها بیش از سقف مجاز است." : "Rate limit reached. Try again soon."
                case 507: return JeffL10n.isPersian ? "فضای ذخیره سرور موقتاً پر است." : "Server storage temporarily full."
                default: return JeffL10n.isPersian ? "آپلود فایل ناموفق بود (کد \(status))." : "File upload failed (HTTP \(status))."
                }
            }()
            cont.resume(throwing: JeffFileUploadError.serverError(status, (serverMsg?.isEmpty == false ? serverMsg! : fallback)))
        }
    }
}

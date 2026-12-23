import UIKit
import SwiftUI

/// Container for the two halves of the backup feature.
///
/// The Settings entry used to be called "Backup" and dropped the user straight
/// into the create-a-backup form, with restore buried as a row inside it. That
/// under-sold what the screen does — restoring is a full flow of its own, and on
/// a new device it is the ONLY one the user wants — so the entry is now
/// "Backup & Restore" and the two flows are peers behind a segmented control.
///
/// Deliberately a thin container: it owns tab selection and the navigation
/// title, nothing else. `BackupSettingsView` and `BackupRestoreView` keep all
/// of their own state and logic exactly as they were, so this reorganisation
/// cannot regress export or restore behaviour.
struct BackupAndRestoreView: View {

    enum Tab: Hashable {
        case backup
        case restore
    }

    /// Which half to show. Defaults to `.backup` so the existing path through
    /// the app is unchanged; the restore deep-link passes `.restore`.
    @State private var tab: Tab

    /// A package to open immediately in the restore tab — set when the user
    /// opened a `.jeffbak` from Files / AirDrop.
    private let initialPackageURL: URL?

    init(initialTab: Tab = .backup, initialPackageURL: URL? = nil) {
        _tab = State(initialValue: initialTab)
        self.initialPackageURL = initialPackageURL
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                Text("Backup").tag(Tab.backup)
                Text("Restore").tag(Tab.restore)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 4)

            // Both children are Forms that own their own scrolling, so they sit
            // directly under the picker rather than inside another container.
            //
            // [T-restore-keep-tab-state] BOTH are always in the hierarchy, with
            // the inactive one hidden — they are NOT switched between.
            //
            // This used to be a `switch`, which removes the inactive branch
            // from the view tree entirely and destroys its `@State` with it.
            // The comment here claimed the opposite, but switching tabs threw
            // away a picked package (and the multi-GB copy it had downloaded),
            // a half-filled passphrase, and the category selection — so a user
            // who glanced at the Backup tab mid-restore came back to an empty
            // screen and had to download the package again.
            //
            // ZStack + opacity/disabled keeps each child alive and keeps its
            // state. `allowsHitTesting` matters as much as `opacity`: an
            // invisible view still receives touches, so without it the hidden
            // tab would swallow taps meant for the visible one.
            ZStack {
                BackupSettingsView(embedded: true)
                    .opacity(tab == .backup ? 1 : 0)
                    .allowsHitTesting(tab == .backup)
                    .accessibilityHidden(tab != .backup)
                BackupRestoreView(initialPackageURL: initialPackageURL, embedded: true)
                    .opacity(tab == .restore ? 1 : 0)
                    .allowsHitTesting(tab == .restore)
                    .accessibilityHidden(tab != .restore)
            }
        }
        .navigationTitle("Backup & Restore")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Folder picker for choosing a backup destination.
///
/// A thin wrapper over `UIDocumentPickerViewController(forOpeningContentTypes:
/// [.folder])` — the same control Settings ▸ Mount External Folders uses, which
/// is deliberately not shared from there because that copy is `private` to its
/// file and this needed no changes to it.
///
/// This IS the "pick a network drive, browse into a directory, save here" flow
/// the feature calls for: servers connected in the Files app (SMB, WebDAV) and
/// cloud accounts all appear in this picker as browsable locations, and iOS
/// handles their protocols and credentials. Writing our own server browser
/// would mean shipping SMB/WebDAV clients to duplicate that.
struct BackupFolderPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController,
                            didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

/// Applies a navigation title only when a view is presented standalone.
///
/// `.navigationTitle("")` is NOT a no-op — an empty title is still a title, and
/// it overrode the container's "Backup & Restore", leaving the nav bar blank.
/// (Caught on device, not by reading the code.) Skipping the modifier entirely
/// is what actually lets the parent's title stand.
struct StandaloneTitle: ViewModifier {
    let title: String
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            content
        }
    }
}


// MARK: - Jeff 4.0 Automatic Local Backup & First-Launch Auto-Restore
struct JeffIOSDetectedBackup: Equatable {
    let url: URL
    let name: String
    let sizeBytes: Int64
    let dateText: String
    let platform: String
}

@MainActor
final class JeffLocalAutoBackupManager: ObservableObject {
    static let shared = JeffLocalAutoBackupManager()

    private static let enabledKey = "jeff_auto_backup_enabled"
    private static let promptDoneKey = "jeff_first_launch_restore_prompt_done"
    private static let lastBackupKey = "jeff_last_auto_backup_ts"
    private static let minInterval: TimeInterval = 300
    private static let autoFileName = "JeffLab-AutoBackup.jeffbak"

    @Published private(set) var detectedBackup: JeffIOSDetectedBackup? = nil
    @Published private(set) var restoring: Bool = false
    @Published var statusNotice: String? = nil

    private var scheduledTask: Task<Void, Never>? = nil
    private var isBackingUp = false
    private var didCheckFirstLaunch = false

    private init() {
        if UserDefaults.standard.object(forKey: Self.enabledKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.enabledKey)
        }
    }

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.enabledKey) }
    }

    static var defaultBackupFolder: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("JeffLabBackups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func scheduleAutoBackup(immediate: Bool = false) {
        guard isEnabled else { return }
        scheduledTask?.cancel()
        scheduledTask = Task {
            if !immediate {
                try? await Task.sleep(nanoseconds: 45_000_000_000)
            }
            guard !Task.isCancelled else { return }
            await performBackupIfNeeded(force: false)
        }
    }

    private func performBackupIfNeeded(force: Bool) async {
        guard isEnabled, !isBackingUp, !BackupRunController.shared.isRunning else { return }
        let now = Date().timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: Self.lastBackupKey)
        if !force && (now - last) < Self.minInterval { return }
        let count = await ChatStore.shared.sessionCount()
        guard count > 0 else { return }

        isBackingUp = true
        var bgId: UIBackgroundTaskIdentifier = .invalid
        bgId = UIApplication.shared.beginBackgroundTask(withName: "JeffAutoBackup") {
            UIApplication.shared.endBackgroundTask(bgId)
            bgId = .invalid
        }
        defer {
            isBackingUp = false
            if bgId != .invalid {
                UIApplication.shared.endBackgroundTask(bgId)
                bgId = .invalid
            }
        }
        do {
            let summary = try await BackupExporter().export(options: BackupExporter.Options())
            let dst = Self.defaultBackupFolder.appendingPathComponent(Self.autoFileName)
            let tmp = Self.defaultBackupFolder.appendingPathComponent("\(Self.autoFileName).tmp")
            let fm = FileManager.default
            if fm.fileExists(atPath: tmp.path) { try? fm.removeItem(atPath: tmp.path) }
            try fm.copyItem(at: summary.packageURL, to: tmp)
            if fm.fileExists(atPath: dst.path) { try? fm.removeItem(atPath: dst.path) }
            try fm.moveItem(at: tmp, to: dst)
            _ = await BackupDestinations.deliver(packageURL: dst)
            try? fm.removeItem(at: summary.packageURL)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastBackupKey)
        } catch {
            // Best-effort silent background backup
        }
    }

    func checkForFirstLaunchBackup() {
        guard !didCheckFirstLaunch else { return }
        didCheckFirstLaunch = true
        if UserDefaults.standard.bool(forKey: Self.promptDoneKey) { return }
        Task {
            let count = await ChatStore.shared.sessionCount()
            if count > 0 {
                UserDefaults.standard.set(true, forKey: Self.promptDoneKey)
                return
            }
            if let found = await findLatestBackup() {
                self.detectedBackup = found
            }
        }
    }

    private func findLatestBackup() async -> JeffIOSDetectedBackup? {
        let fm = FileManager.default
        var candidates: [URL] = []
        let defDir = Self.defaultBackupFolder
        if let items = try? fm.contentsOfDirectory(at: defDir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) {
            for u in items where u.pathExtension.lowercased() == "jeffbak" {
                candidates.append(u)
            }
        }
        let destPkgs = BackupDestinations.listPackages()
        for p in destPkgs {
            candidates.append(p.url)
        }
        let best = candidates.max { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da < db
        }
        guard let url = best else { return nil }
        let vals = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let sz = Int64(vals?.fileSize ?? 0)
        guard sz > 100 else { return nil }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        let dateStr = vals?.contentModificationDate.map { df.string(from: $0) } ?? ""
        let manifest = try? await BackupImporter().inspect(packageURL: url)
        return JeffIOSDetectedBackup(
            url: url,
            name: url.lastPathComponent,
            sizeBytes: sz,
            dateText: dateStr,
            platform: manifest?.app.platform ?? ""
        )
    }

    func declineRestore() {
        UserDefaults.standard.set(true, forKey: Self.promptDoneKey)
        detectedBackup = nil
        statusNotice = JeffL10n.isPersian
            ? "هر زمان خواستید می‌توانید از مسیر Settings ← Backup & Restore بکاپ قبلی را برگردانی کنید."
            : "You can restore this backup anytime later from Settings → Backup & Restore."
    }

    func acceptRestore() {
        guard let info = detectedBackup, !restoring else { return }
        restoring = true
        Task {
            defer { self.restoring = false }
            do {
                _ = try await BackupImporter().import(from: info.url, options: BackupImporter.Options())
                UserDefaults.standard.set(true, forKey: Self.promptDoneKey)
                self.detectedBackup = nil
                self.statusNotice = JeffL10n.isPersian
                    ? "بکاپ با موفقیت بازیابی شد."
                    : "Backup restored successfully."
            } catch {
                UserDefaults.standard.set(true, forKey: Self.promptDoneKey)
                self.detectedBackup = nil
                self.statusNotice = JeffL10n.isPersian
                    ? "بازیابی انجام نشد؛ می‌توانید از Settings ← Backup & Restore دوباره تلاش کنید."
                    : "Restore failed. You can retry from Settings → Backup & Restore."
            }
        }
    }

    static func formatSize(_ bytes: Int64) -> String {
        let mb = Double(bytes) / (1024.0 * 1024.0)
        if mb >= 1.0 { return String(format: "%.1f MB", mb) }
        return "\(max(1, bytes / 1024)) KB"
    }
}

struct JeffFirstLaunchRestoreOverlay: View {
    @ObservedObject private var mgr = JeffLocalAutoBackupManager.shared
    private var isFa: Bool { JeffL10n.isPersian }

    var body: some View {
        Group {
            if let found = mgr.detectedBackup {
                ZStack {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.counterclockwise.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(.primary)
                            Text(JeffL10n.t("Previous Backup Found", fa: "بکاپ قبلی پیدا شد"))
                                .font(.headline.bold())
                                .foregroundStyle(.primary)
                        }
                        Text(JeffL10n.t(
                            "A backup was found on your device. Would you like to restore your previous data?",
                            fa: "یک نسخه پشتیبان روی دستگاه شما شناسایی شد. می‌خواهید اطلاعات قبلی بازیابی شود؟"
                        ))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(JeffL10n.t("File", fa: "فایل")): \(found.name)").font(.caption)
                            Text("\(JeffL10n.t("Size", fa: "حجم")): \(JeffLocalAutoBackupManager.formatSize(found.sizeBytes))").font(.caption)
                            if !found.dateText.isEmpty {
                                Text("\(JeffL10n.t("Date", fa: "تاریخ")): \(found.dateText)").font(.caption)
                            }
                            if !found.platform.isEmpty {
                                Text("\(JeffL10n.t("Platform", fa: "پلتفرم")): \(found.platform)").font(.caption)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))

                        HStack(spacing: 10) {
                            Button {
                                mgr.declineRestore()
                            } label: {
                                Text(JeffL10n.t("Not Now", fa: "خیر"))
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(.primary)
                            }
                            .buttonStyle(.plain)
                            .disabled(mgr.restoring)

                            Button {
                                mgr.acceptRestore()
                            } label: {
                                Text(mgr.restoring
                                     ? JeffL10n.t("Restoring...", fa: "در حال بازیابی...")
                                     : JeffL10n.t("Restore", fa: "بازگردانی"))
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color.primary, in: RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(Color(UIColor.systemBackground))
                            }
                            .buttonStyle(.plain)
                            .disabled(mgr.restoring)
                        }
                    }
                    .padding(22)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.primary.opacity(0.1), lineWidth: 1))
                    .padding(.horizontal, 24)
                }
                .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
            } else if let msg = mgr.statusNotice {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    VStack(spacing: 14) {
                        Text(msg)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                        Button {
                            mgr.statusNotice = nil
                        } label: {
                            Text(JeffL10n.t("OK", fa: "متوجه شدم"))
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.primary, in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(Color(UIColor.systemBackground))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 30)
                }
                .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
            }
        }
    }
}

//
//  AudioAttachment.swift
//  JeffLab - markdown renderer module (Views/Chat/Markdown)
//
//  Layer: Attachments.
//
//  Markdown audio link: an inline player row driven by the shared
//  GlobalAudioPlayer (InlineAudioController). Taps on the row are handled by
//  AudioTapGesture in Media/MediaPreviewPresentation.swift.
//
//  Module map and conventions: Bridge/SelectableMarkdownView.swift.
//

import AVFoundation
import CoreMedia
import Combine
import CoreText
import Photos
import SwiftUI
import UIKit

// MARK: - Audio Attachment

final class AudioAttachment: NSTextAttachment {
    let source: String
    let title: String?
    let theme: SelectableMarkdownTheme
    private var resolvedURL: URL?
    private var isRemoteOrData = false

    static let attachmentHeight: CGFloat = 70

    init(source: String, title: String? = nil, theme: SelectableMarkdownTheme) {
        self.source = source
        self.title = title
        self.theme = theme
        super.init(data: nil, ofType: nil)
        self.image = Self.transparentImage
        resolveURL()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private static let transparentImage: UIImage = {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { _ in }
    }()

    private func resolveURL() {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let low = trimmed.lowercased()
        if low.hasPrefix("http://") || low.hasPrefix("https://") || low.hasPrefix("data:audio/") {
            isRemoteOrData = true
            let cached = JeffMediaDiskCache.fileURL(for: trimmed)
            if FileManager.default.fileExists(atPath: cached.path) {
                resolvedURL = cached
            }
            return
        }
        // Only strip query parameters for jeff:// local sandbox resolution.
        let cleanSource: String
        if let url = URL(string: trimmed), var components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            components.queryItems = nil
            cleanSource = components.url?.absoluteString ?? trimmed
        } else {
            cleanSource = trimmed
        }
        if let url = URL(string: cleanSource), (url.scheme == "jefflab" || url.scheme == "jeff") {
            resolvedURL = resolveJeffLabFileURLForNativeText(url: url)
        } else if let url = URL(string: cleanSource) {
            resolvedURL = url
        }
    }

    override func attachmentBounds(for textContainer: NSTextContainer?, proposedLineFragment lineFrag: CGRect, glyphPosition position: CGPoint, characterIndex charIndex: Int) -> CGRect {
        let width = lineFrag.width
        return CGRect(x: 0, y: 0, width: width, height: Self.attachmentHeight)
    }

    func makeView(width: CGFloat) -> UIView {
        let maxW = width
        let h = Self.attachmentHeight

        let container = UIView(frame: CGRect(x: 0, y: 0, width: width, height: h))
        container.backgroundColor = .clear

        let bg = UIView(frame: CGRect(x: 0, y: 0, width: maxW, height: h))
        bg.backgroundColor = .secondarySystemBackground
        bg.layer.cornerRadius = 10
        bg.clipsToBounds = true
        container.addSubview(bg)

        let displayName: String = {
            if let t = title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { return t }
            if source.lowercased().hasPrefix("data:") { return "Audio" }
            let rawFilename = source.components(separatedBy: "/").last ?? source
            let clean = rawFilename.components(separatedBy: "?").first ?? rawFilename
            return clean.removingPercentEncoding ?? clean
        }()

        // Waveform icon + filename
        let waveIcon = UIImageView(image: UIImage(systemName: "waveform"))
        waveIcon.tintColor = .secondaryLabel
        waveIcon.frame = CGRect(x: 10, y: 8, width: 14, height: 14)
        bg.addSubview(waveIcon)

        let nameLabel = UILabel()
        nameLabel.text = displayName
        nameLabel.font = .systemFont(ofSize: 12)
        nameLabel.textColor = .secondaryLabel
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.frame = CGRect(x: 28, y: 8, width: maxW - 64, height: 16)
        bg.addSubview(nameLabel)

        // Play button
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        let playBtn = UIButton(type: .system)
        playBtn.setImage(UIImage(systemName: "play.circle.fill", withConfiguration: iconConfig), for: .normal)
        playBtn.tintColor = .systemOrange
        playBtn.frame = CGRect(x: 10, y: 30, width: 30, height: 30)
        bg.addSubview(playBtn)

        // Slider
        let slider = UISlider()
        slider.minimumTrackTintColor = .systemOrange
        slider.frame = CGRect(x: 46, y: 34, width: maxW - 104, height: 22)
        slider.value = 0
        bg.addSubview(slider)

        // Duration label
        let durLabel = UILabel()
        durLabel.text = "--:--"
        durLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        durLabel.textColor = .secondaryLabel
        durLabel.textAlignment = .right
        durLabel.frame = CGRect(x: maxW - 54, y: 36, width: 44, height: 16)
        bg.addSubview(durLabel)

        // Tap on filename area opens fullscreen audio preview (leaves expandBtn clear on trailing edge)
        let tapTarget = UIView(frame: CGRect(x: 0, y: 0, width: max(0, maxW - 34), height: 28))
        tapTarget.backgroundColor = .clear
        tapTarget.isUserInteractionEnabled = true
        bg.addSubview(tapTarget)
        let audioTap = AudioTapGesture(target: nil, action: nil)
        audioTap.fileURL = resolvedURL
        audioTap.addTarget(audioTap, action: #selector(AudioTapGesture.handleTap))
        tapTarget.addGestureRecognizer(audioTap)

        // Expand button (top-right)
        let expandBtn = UIButton(type: .system)
        let expandConfig = UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        expandBtn.setImage(UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: expandConfig), for: .normal)
        expandBtn.tintColor = .secondaryLabel
        expandBtn.frame = CGRect(x: maxW - 28, y: 6, width: 22, height: 22)
        bg.addSubview(expandBtn)

        let expandTap = AudioTapGesture(target: nil, action: nil)
        expandTap.fileURL = resolvedURL
        expandTap.addTarget(expandTap, action: #selector(AudioTapGesture.handleTap))
        expandBtn.addTarget(expandTap, action: #selector(AudioTapGesture.handleTap), for: .touchUpInside)
        objc_setAssociatedObject(expandBtn, &AudioTapGesture.expandTapKey, expandTap, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)

        let controller = InlineAudioController(
            source: source,
            initialFileURL: resolvedURL,
            isRemoteOrData: isRemoteOrData,
            playButton: playBtn,
            slider: slider,
            durationLabel: durLabel,
            expandTap: expandTap,
            titleTap: audioTap
        )
        objc_setAssociatedObject(bg, &InlineAudioController.associatedKey, controller, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)

        return container
    }
}

/// Manages inline audio UI by downloading remote/data audio locally and delegating to GlobalAudioPlayer.
private final class InlineAudioController: NSObject {
    static var associatedKey: UInt8 = 0

    private let source: String
    private var fileURL: URL?
    private let isRemoteOrData: Bool
    private weak var playButton: UIButton?
    private weak var slider: UISlider?
    private weak var durationLabel: UILabel?
    private weak var expandTap: AudioTapGesture?
    private weak var titleTap: AudioTapGesture?
    private var isDownloading = false
    private var downloadFailed = false
    private var playWhenReady = false
    private var cancellables = Set<AnyCancellable>()

    init(
        source: String,
        initialFileURL: URL?,
        isRemoteOrData: Bool,
        playButton: UIButton,
        slider: UISlider,
        durationLabel: UILabel,
        expandTap: AudioTapGesture,
        titleTap: AudioTapGesture
    ) {
        self.source = source
        self.fileURL = initialFileURL
        self.isRemoteOrData = isRemoteOrData
        self.playButton = playButton
        self.slider = slider
        self.durationLabel = durationLabel
        self.expandTap = expandTap
        self.titleTap = titleTap
        super.init()

        playButton.addTarget(self, action: #selector(togglePlayPause), for: .touchUpInside)
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        if let initialFileURL {
            probeDuration(at: initialFileURL)
        } else if isRemoteOrData {
            startDownload()
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let gp = GlobalAudioPlayer.shared
            let iconConfig = UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)

            gp.$isPlaying.combineLatest(gp.$activeFileURL)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] playing, activeURL in
                    guard let self, let url = self.fileURL else { return }
                    let isActive = activeURL == url
                    let icon = isActive && playing ? "pause.circle.fill" : "play.circle.fill"
                    self.playButton?.setImage(UIImage(systemName: icon, withConfiguration: iconConfig), for: .normal)
                }
                .store(in: &self.cancellables)

            gp.$currentTime.combineLatest(gp.$activeFileURL)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] time, activeURL in
                    guard let self, let url = self.fileURL else { return }
                    if activeURL == url {
                        self.slider?.value = Float(time)
                    }
                }
                .store(in: &self.cancellables)

            gp.$duration.combineLatest(gp.$activeFileURL)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] dur, activeURL in
                    guard let self, let url = self.fileURL, dur > 0 else { return }
                    if activeURL == url {
                        self.slider?.maximumValue = Float(dur)
                        self.durationLabel?.text = Self.formatTime(dur)
                    }
                }
                .store(in: &self.cancellables)
        }
    }

    private func probeDuration(at localURL: URL) {
        Task.detached(priority: .userInitiated) { [weak self] in
            var dur: TimeInterval = 0
            if let p = try? AVAudioPlayer(contentsOf: localURL) {
                p.prepareToPlay()
                dur = p.duration
            } else {
                let asset = AVURLAsset(url: localURL)
                if let cm = try? await asset.load(.duration) {
                    let s = CMTimeGetSeconds(cm)
                    if s.isFinite && s > 0 { dur = s }
                }
            }
            guard dur > 0 else { return }
            await MainActor.run { [weak self] in
                self?.slider?.maximumValue = Float(dur)
                self?.durationLabel?.text = Self.formatTime(dur)
            }
        }
    }

    private func startDownload() {
        guard !isDownloading else { return }
        isDownloading = true
        downloadFailed = false
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.durationLabel?.text = "..."
            let local = await JeffMediaDiskCache.downloadAndCacheAudio(url: URL(string: self.source), rawSource: self.source)
            self.isDownloading = false
            if let local {
                self.fileURL = local
                self.expandTap?.fileURL = local
                self.titleTap?.fileURL = local
                self.durationLabel?.text = "--:--"
                self.probeDuration(at: local)
                if self.playWhenReady {
                    self.playWhenReady = false
                    GlobalAudioPlayer.shared.play(url: local)
                }
            } else {
                self.downloadFailed = true
                self.playWhenReady = false
                self.durationLabel?.text = "Retry"
            }
        }
    }

    @MainActor @objc private func togglePlayPause() {
        if let url = fileURL {
            let gp = GlobalAudioPlayer.shared
            if gp.isActive(url: url) {
                gp.togglePlayPause()
            } else {
                gp.play(url: url)
            }
        } else if isRemoteOrData {
            playWhenReady = true
            if !isDownloading {
                startDownload()
            }
        }
    }

    @MainActor @objc private func sliderChanged() {
        guard let url = fileURL, let slider else { return }
        let gp = GlobalAudioPlayer.shared
        if gp.isActive(url: url) {
            gp.seek(to: TimeInterval(slider.value))
        }
    }

    static func formatTime(_ t: TimeInterval) -> String {
        let m = Int(t) / 60
        let s = Int(t) % 60
        return String(format: "%d:%02d", m, s)
    }
}

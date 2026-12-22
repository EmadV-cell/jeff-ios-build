import SwiftUI
import UIKit

struct EmptyChatDirectoryTimeline: View {
    var onBrowse: () -> Void
    var modelId: String = "jeff-4.0-lite"
    var onSelectPrompt: ((String) -> Void)? = nil

    @ObservedObject private var modeMgr = JeffModeManager.shared

    var body: some View {
        let isDo = modeMgr.isDoMode
        let isFa = JeffI18n.isPersian
        let tint = JeffModelMeta.tint(for: modelId)
        let accent: Color = isDo ? Color(red: 0.22, green: 0.74, blue: 0.97) : Color(red: 0.20, green: 0.83, blue: 0.60)
        let cards = JeffModeManager.suggestedPrompts(for: modelId, isDo: isDo, isFa: isFa)

        VStack(spacing: 16) {
            VStack(spacing: 7) {
                Image("JeffBrandLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(tint.opacity(0.4), lineWidth: 1.2))
                    .shadow(color: tint.opacity(0.22), radius: 10, x: 0, y: 4)

                HStack(spacing: 7) {
                    Text(JeffModelMeta.displayName(for: modelId))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatColors.primaryText)
                    Text(isDo ? JeffI18n.t("mode_do_full") : JeffI18n.t("mode_chat_full"))
                        .font(.system(size: 10.5, weight: .bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(accent.opacity(0.14), in: Capsule())
                        .foregroundStyle(accent)
                }

                let sub = JeffModelMeta.subtitle(for: modelId)
                if !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(ChatColors.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                    Button {
                        if let onSelectPrompt {
                            onSelectPrompt(card.prompt)
                        } else {
                            UIPasteboard.general.string = card.prompt
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            Image(systemName: card.icon == "terminal" ? "sparkles" : card.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(accent)
                                .frame(width: 28, height: 28)
                                .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                            Text(card.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(ChatColors.primaryText)
                                .lineLimit(1)
                            Text(card.prompt)
                                .font(.system(size: 11))
                                .foregroundStyle(ChatColors.secondaryText)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
                        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16).stroke(
                                LinearGradient(
                                    colors: [tint.opacity(0.28), Color.primary.opacity(0.06)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .id("\(modelId)|\(isDo)|\(JeffI18n.langCode)")
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: "\(modelId)|\(isDo)")

            if isDo {
                Button(action: onBrowse) {
                    HStack(spacing: 5) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(JeffI18n.pick(en: "Workspace Files", fa: "فایل‌های فضای کاری", ar: "ملفات العمل", tr: "Çalışma Dosyaları", ru: "Файлы рабочей области"))
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(ChatColors.secondaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color(UIColor.tertiarySystemFill), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .environment(\.layoutDirection, JeffI18n.isRTL ? .rightToLeft : .leftToRight)
    }
}

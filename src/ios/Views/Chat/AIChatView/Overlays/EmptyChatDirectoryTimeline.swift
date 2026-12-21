//
//  EmptyChatDirectoryTimeline.swift
//  JeffLab - Per-model suggested prompt cards (Chat / Do aware)
//

import SwiftUI
import UIKit

struct EmptyChatDirectoryTimeline: View {
    var onBrowse: () -> Void
    var modelId: String = "jeff-4.0-lite"
    var onSelectPrompt: ((String) -> Void)? = nil

    @ObservedObject private var modeMgr = JeffModeManager.shared
    private var isFa: Bool { JeffL10n.isPersian }

    private var friendlyModelName: String {
        let mk = modelId.lowercased()
        if mk.contains("ultra") { return "Jeff 4.0 Ultra" }
        if mk.contains("max") { return "Jeff 4.0 Max" }
        if mk.contains("thund") { return "Jeff 4.0 Thund" }
        return "Jeff 4.0 Lite"
    }

    var body: some View {
        let cards = JeffModeManager.suggestedPrompts(for: modelId, isDo: modeMgr.isDoMode, isFa: isFa)
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(modeMgr.isDoMode ? Color.cyan : Color.green)
                        .frame(width: 7, height: 7)
                    Text(friendlyModelName)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatColors.primaryText)
                    Text(modeMgr.isDoMode ? (isFa ? "حالت انجام" : "Do Mode") : (isFa ? "حالت چت" : "Chat Mode"))
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background((modeMgr.isDoMode ? Color.cyan : Color.green).opacity(0.14), in: Capsule())
                        .foregroundStyle(modeMgr.isDoMode ? Color.cyan : Color.green)
                }
                Text(modeMgr.isDoMode
                     ? (isFa ? "ابزارهای لینوکس، فایل، مرورگر و ایجنت فعال است" : "Shell, files, browser & full agent tools ready")
                     : (isFa ? "گفتگوی سریع و سبک بدون ابزارهای سیستمی" : "Fast direct chat with agentic tools paused"))
                    .font(.system(size: 12))
                    .foregroundStyle(ChatColors.secondaryText)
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
                        VStack(alignment: .leading, spacing: 6) {
                            Image(systemName: card.icon)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(modeMgr.isDoMode ? Color.cyan : Color.primary)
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
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .background(Color(UIColor.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            if modeMgr.isDoMode {
                Button(action: onBrowse) {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 11, weight: .semibold))
                        Text(isFa ? "مرور فایل‌های فضای کاری" : "Browse workspace files")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(ChatColors.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(UIColor.tertiarySystemFill), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .environment(\.layoutDirection, isFa ? .rightToLeft : .leftToRight)
    }
}

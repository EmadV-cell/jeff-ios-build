//
//  ContentView+EmptyState.swift
//  Jeff - home screen empty state
//

import SwiftUI
import UIKit

extension ContentView {
    // MARK: - Empty State

    func hidesFABForOnboarding(listIsEmpty: Bool) -> Bool {
        false
    }

    var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()

            Image("JeffBrandLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(UIColor.separator), lineWidth: 0.6)
                )

            VStack(spacing: 8) {
                Text("Jeff")
                    .font(.title2.bold())
                Text(JeffL10n.t(
                    "Your intelligent on-device agent is ready.",
                    fa: "دستیار هوشمند جف آماده شروع گفتگو است."
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }

            Button {
                switchToSession(Self.makeNewSessionId())
            } label: {
                Label(
                    JeffL10n.t("Start New Chat", fa: "شروع گفتگوی جدید"),
                    systemImage: "square.and.pencil"
                )
                .font(.headline)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color.accentColor, in: Capsule())
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 32)
    }
}

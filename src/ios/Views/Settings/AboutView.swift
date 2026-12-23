import SwiftUI
import UIKit

struct AboutView: View {
    private let appVersion: String = {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }()

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image("JeffBrandLogo")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color(UIColor.separator), lineWidth: 0.6)
                        )
                    Text("Jeff")
                        .font(.title2.bold())
                    Text("Version \(appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(JeffL10n.t(
                        "Jeff — Your intelligent AI workspace and autonomous agent powered by Jeff Lab.",
                        fa: "Jeff — دستیار هوشمند و ایجنت توانمند شما، توسعه‌یافته توسط Jeff Lab."
                    ))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .listRowBackground(Color.clear)
            }

            Section(JeffL10n.t("Updates", fa: "بروزرسانی")) {
                NavigationLink {
                    JeffUpdatesView()
                } label: {
                    Label(JeffL10n.t("Updates & Auto-Updates", fa: "بروزرسانی‌ها و آپدیت خودکار"), systemImage: "arrow.down.app")
                }
            }

            Section(JeffL10n.t("Links", fa: "لینک‌ها")) {
                if let siteUrl = URL(string: "https://jefflab.ir") {
                    Link(destination: siteUrl) {
                        Label {
                            HStack {
                                Text(JeffL10n.t("Jeff Lab Website", fa: "وب‌سایت Jeff Lab"))
                                    .foregroundStyle(Color(UIColor.label))
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "globe")
                        }
                    }
                }
                if let privacyUrl = URL(string: "https://jefflab.ir/privacy") {
                    Link(destination: privacyUrl) {
                        Label {
                            HStack {
                                Text(JeffL10n.t("Privacy & Terms", fa: "حریم خصوصی و قوانین"))
                                    .foregroundStyle(Color(UIColor.label))
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "hand.raised.fill")
                        }
                    }
                }
                if let mailUrl = URL(string: "mailto:support@jefflab.ir") {
                    Link(destination: mailUrl) {
                        Label {
                            HStack {
                                Text(JeffL10n.t("Contact Support", fa: "ارتباط با پشتیبانی"))
                                    .foregroundStyle(Color(UIColor.label))
                                Spacer()
                                Image(systemName: "envelope")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "envelope.circle.fill")
                        }
                    }
                }
            }
        }
        .navigationTitle(JeffL10n.t("About Jeff", fa: "درباره Jeff"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

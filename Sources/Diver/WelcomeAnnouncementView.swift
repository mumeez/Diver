import SwiftUI
import AppKit

enum DiverAnnouncementTracker {
    static var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.2.2-beta"
    }

}

struct WelcomeAnnouncementView: View {
    @Bindable var store: DiverStore
    var body: some View {
        let t = store.theme
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack(spacing: 14) {
                    appIconView
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: Color.black.opacity(0.35), radius: 8, y: 4)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("What’s New in Diver")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(t.textPrimary)

                            Text("v\(DiverAnnouncementTracker.currentVersion)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(t.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(t.accent.opacity(0.14))
                                .clipShape(Capsule())
                        }
                        Text("Fast, native macOS tiling file manager")
                            .font(.subheadline)
                            .foregroundStyle(t.textSecondary)
                    }

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(t.textSecondary)
                            .frame(width: 26, height: 26)
                            .background(t.background.opacity(0.75))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                // Highlights
                VStack(alignment: .leading, spacing: 9) {
                    Text("HIGHLIGHTS")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(t.textSecondary)

                    highlightRow(
                        icon: "rectangle.split.2x2",
                        text: "Dwindle & Scroll tiling with mouse resizing and ⌘⌥+Arrows focus"
                    )
                    highlightRow(
                        icon: "cursorarrow.motionlines",
                        text: "Marquee & Shift multi-select, multi-file drag & drop, async ops & ⌘Z Undo"
                    )
                    highlightRow(
                        icon: "paintpalette",
                        text: "8 curated themes (including E-Ink Night) + Ghostty-style ~/.config/diver/config"
                    )
                }

                Divider().overlay(t.border)

                HStack {
                    Text("by mumeez").foregroundStyle(t.textSecondary)
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
            .frame(width: 520)
            .background(t.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(t.border, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.45), radius: 28, y: 12)
        }
    }

    @ViewBuilder
    private var appIconView: some View {
        if let url = store.appIcon.imageURL(), let nsImg = NSImage(contentsOf: url) {
            Image(nsImage: nsImg)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }

    private func highlightRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(store.theme.accent)
                .frame(width: 18, alignment: .center)
                .padding(.top, 1)
            Text(text)
                .font(.caption)
                .foregroundStyle(store.theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.16)) {
            store.showWelcomeAnnouncement = false
        }
    }
}

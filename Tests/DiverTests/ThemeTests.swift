import Testing
import SwiftUI
@testable import DiverCore

@MainActor
struct ThemeTests {
    private func freshStore(_ suffix: String) -> ThemeStore {
        ThemeStore(defaults: UserDefaults(suiteName: "diver.tests.\(suffix)")!)
    }

    @Test func allSixThemesLoad() {
        let store = freshStore("count")
        #expect(store.themes.count == 6)
        #expect(Set(store.themes.map(\.id)).count == 6)
    }

    @Test func approvedPrimaryAccents() {
        let store = freshStore("accents")
        let accents = Dictionary(uniqueKeysWithValues: store.themes.map { ($0.id, $0.tokens.accent) })
        #expect(accents["catppuccin-frappe"] == "#08b9a1")
        #expect(accents["rose-pine-moon"] == "#c4a7e7")
        #expect(accents["dracula"] == "#50fa7b")
        #expect(accents["gruvbox-dark"] == "#fe8019")
        #expect(accents["tokyo-night"] == "#7aa2f7")
        #expect(accents["rose-pine-dawn"] == "#907aa9")
    }

    @Test func activeBorderMatchesAccentForUpdatedThemes() {
        let store = freshStore("active-borders")
        let frappe = store.theme(id: "catppuccin-frappe")
        let dracula = store.theme(id: "dracula")
        #expect(frappe?.tokens.accent == "#08b9a1")
        #expect(frappe?.tokens.borderActive == "#08b9a1")
        #expect(dracula?.tokens.accent == "#50fa7b")
        #expect(dracula?.tokens.borderActive == "#50fa7b")
    }

    @Test func rosepineDawnUsesCurrentOfficialTextColor() {
        let store = freshStore("dawn")
        let dawn = store.theme(id: "rose-pine-dawn")
        #expect(dawn?.appearance == .light)
        #expect(dawn?.tokens.textPrimary == "#464261")
        #expect(dawn?.tokens.textPrimary != "#575279")
    }

    @Test func followSystemPairDefaultsToMoonAndDawn() {
        let store = freshStore("pair")
        #expect(store.followsSystem)
        #expect(store.activeTheme(for: .dark).id == "rose-pine-moon")
        #expect(store.activeTheme(for: .light).id == "rose-pine-dawn")
    }

    @Test func manualSelectionOverridesSystemAppearance() {
        let store = freshStore("manual")
        store.followsSystem = false
        store.selectedID = "dracula"
        #expect(store.activeTheme(for: .light).id == "dracula")
        #expect(store.activeTheme(for: .dark).id == "dracula")
    }
}

import AppIntents
import UniformTypeIdentifiers

/// Shortcuts action: receives the screenshot taken by the built-in
/// "Take Screenshot" action and opens the app to translate it in place.
///
/// Shortcut recipe:
///   1. Take Screenshot
///   2. Translate Screen to Arabic  (this intent, fed with the screenshot)
/// Then assign that shortcut to AssistiveTouch Single-Tap or the Action Button.
struct TranslateScreenIntent: AppIntent {
    static let title: LocalizedStringResource = "Translate Screen to Arabic"
    static let description = IntentDescription(
        "Translates the text in a screenshot to Arabic, drawn over the original text in its place."
    )
    static let openAppWhenRun: Bool = true

    @Parameter(
        title: "Screenshot",
        description: "The screenshot to translate.",
        supportedContentTypes: [.image],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Translate \(\.$screenshot) to Arabic")
    }

    func perform() async throws -> some IntentResult {
        try PendingImageStore.save(screenshot.data, mode: .translate)
        return .result()
    }
}

struct TarjimShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TranslateScreenIntent(),
            phrases: ["Translate my screen with \(.applicationName)"],
            shortTitle: "Translate Screen",
            systemImageName: "character.bubble"
        )
        AppShortcut(
            intent: AskScreenIntent(),
            phrases: ["Ask AI about my screen with \(.applicationName)"],
            shortTitle: "Ask AI About Screen",
            systemImageName: "sparkles"
        )
    }
}

import AppIntents
import UniformTypeIdentifiers

/// Shortcuts action: receives the screenshot taken by the built-in
/// "Take Screenshot" action and opens the app so the user can circle
/// something on it and ask AI about the circled part.
///
/// Shortcut recipe:
///   1. Take Screenshot
///   2. Ask AI About Screen  (this intent, fed with the screenshot)
/// Then assign that shortcut to AssistiveTouch Double-Tap.
struct AskScreenIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask AI About Screen"
    static let description = IntentDescription(
        "Opens the screenshot so you can circle something and ask AI about it."
    )
    static let openAppWhenRun: Bool = true

    @Parameter(
        title: "Screenshot",
        description: "The screenshot to ask about.",
        supportedContentTypes: [.image],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var screenshot: IntentFile

    static var parameterSummary: some ParameterSummary {
        Summary("Ask AI about \(\.$screenshot)")
    }

    func perform() async throws -> some IntentResult {
        try PendingImageStore.save(screenshot.data, mode: .ask)
        return .result()
    }
}

import NaturalLanguage
import PhotosUI
import SwiftUI
import Translation

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var originalImage: UIImage?
    @State private var translatedImage: UIImage?
    @State private var showOriginal = false
    @State private var isWorking = false
    @State private var status = "اضغط الزر العائم في أي تطبيق، أو اختر لقطة شاشة من هنا."
    @State private var pickerItem: PhotosPickerItem?
    @State private var askImage: UIImage?

    @State private var pendingBlocks: [TextBlock] = []
    @State private var translationConfiguration: TranslationSession.Configuration?

    var body: some View {
        NavigationStack {
            if let askImage {
                AskView(image: askImage) { self.askImage = nil }
            } else {
            mainView
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .translationTask(translationConfiguration) { session in
            await translatePendingBlocks(with: session)
        }
        .onChange(of: pickerItem) { _, newItem in
            Task {
                guard let newItem,
                      let data = try? await newItem.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { return }
                await process(image)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { loadPendingScreenshot() }
        }
        .onAppear { loadPendingScreenshot() }
    }

    private var mainView: some View {
            VStack(spacing: 16) {
                if let image = showOriginal ? originalImage : (translatedImage ?? originalImage) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 8)
                        .onTapGesture { showOriginal.toggle() }
                    Text(showOriginal ? "دي الشاشة الأصلية — اضغط للرجوع للترجمة" : "اضغط على الصورة لمقارنتها بالأصل")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ContentUnavailableView(
                        "ترجم الشاشة",
                        systemImage: "character.bubble",
                        description: Text("الترجمة العربية هتظهر فوق النص الأصلي في مكانه.")
                    )
                }

                if isWorking {
                    ProgressView("بقرأ الشاشة وبترجمها…")
                }
                Text(status)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                HStack {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("اختر لقطة شاشة", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(.borderedProminent)

                    if let originalImage {
                        Button {
                            askImage = originalImage
                        } label: {
                            Label("اسأل عن الشاشة", systemImage: "sparkles")
                        }
                        .buttonStyle(.bordered)
                    }

                    if let translatedImage, let fileURL = export(translatedImage) {
                        ShareLink(item: fileURL) {
                            Label("مشاركة", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
            .navigationTitle("ترجم الشاشة")
    }

    private func loadPendingScreenshot() {
        guard let pending = PendingImageStore.loadAndClear() else { return }
        if pending.mode == .ask {
            originalImage = pending.image
            askImage = pending.image
        } else {
            askImage = nil
            Task { await process(pending.image) }
        }
    }

    @MainActor
    private func process(_ image: UIImage) async {
        originalImage = image
        translatedImage = nil
        showOriginal = false
        isWorking = true
        status = "بقرأ النص اللي في الشاشة…"

        do {
            let blocks = try await OCRService.recognizeText(in: image)
            guard !blocks.isEmpty else {
                isWorking = false
                status = "ما لقيتش نص واضح في الشاشة دي. جرّب شاشة النص فيها أكبر."
                return
            }

            let allText = blocks.map(\.originalText).joined(separator: "\n")
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(allText)
            let sourceCode = recognizer.dominantLanguage?.rawValue ?? "en"

            if sourceCode.hasPrefix("ar") {
                isWorking = false
                status = "النص اللي في الشاشة عربي أصلًا."
                return
            }

            pendingBlocks = blocks
            status = "بترجم \(blocks.count) سطر للعربية…"
            let configuration = TranslationSession.Configuration(
                source: Locale.Language(identifier: sourceCode),
                target: Locale.Language(identifier: "ar")
            )
            if translationConfiguration == nil {
                translationConfiguration = configuration
            } else {
                translationConfiguration = configuration
                translationConfiguration?.invalidate()
            }
        } catch {
            isWorking = false
            status = "حصلت مشكلة أثناء قراءة الشاشة: \(error.localizedDescription)"
        }
    }

    @MainActor
    private func translatePendingBlocks(with session: TranslationSession) async {
        guard !pendingBlocks.isEmpty, let image = originalImage else { return }
        let blocks = pendingBlocks
        pendingBlocks = []

        do {
            let requests = blocks.map {
                TranslationSession.Request(sourceText: $0.originalText, clientIdentifier: $0.id.uuidString)
            }
            var translations: [String: String] = [:]
            for try await response in session.translate(batch: requests) {
                if let identifier = response.clientIdentifier {
                    translations[identifier] = response.targetText
                }
            }

            let translatedBlocks = blocks.map { block -> TextBlock in
                var copy = block
                copy.translatedText = translations[block.id.uuidString] ?? block.originalText
                return copy
            }
            translatedImage = OverlayRenderer.render(image: image, blocks: translatedBlocks)
            status = "تمام. ارجع للتطبيق الأصلي، واضغط الزر تاني لما الشاشة تتغير."
        } catch {
            status = "الترجمة ما كملتش. لو دي أول مرة، وافق على تنزيل نموذج اللغة وجرّب تاني."
        }
        isWorking = false
    }

    private func export(_ image: UIImage) -> URL? {
        guard let data = image.pngData() else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("translated-screen.png")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

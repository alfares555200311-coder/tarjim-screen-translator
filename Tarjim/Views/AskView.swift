import SwiftUI

/// Circle something on the screenshot, then ask AI about the circled part.
struct AskView: View {
    let image: UIImage
    var onClose: () -> Void

    @State private var points: [CGPoint] = []
    @State private var question = "إيه ده؟ اشرح لي اللي في الصورة دي."
    @State private var answer = ""
    @State private var isAsking = false
    @State private var showKeySheet = false
    @State private var keyDraft = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("ارسم دايرة بإصبعك حوالين الحاجة اللي عايز تسأل عنها، أو سيبها من غير تحديد للسؤال عن الشاشة كلها.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                GeometryReader { geometry in
                    let width = geometry.size.width
                    let height = width * image.size.height / max(image.size.width, 1)
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .frame(width: width, height: height)
                        Path { path in
                            guard let first = points.first else { return }
                            path.move(to: first)
                            for point in points.dropFirst() {
                                path.addLine(to: point)
                            }
                        }
                        .stroke(Color.pink, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    }
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                points.append(value.location)
                            }
                    )
                }
                .aspectRatio(image.size.width / max(image.size.height, 1), contentMode: .fit)

                HStack {
                    Button {
                        points = []
                    } label: {
                        Label("امسح التحديد", systemImage: "eraser")
                    }
                    .buttonStyle(.bordered)
                    .disabled(points.isEmpty)

                    Button {
                        keyDraft = APIKeyStore.load()
                        showKeySheet = true
                    } label: {
                        Label("مفتاح Gemini", systemImage: "key")
                    }
                    .buttonStyle(.bordered)
                }

                TextField("سؤالك عن اللي حددته", text: $question, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...3)

                Button {
                    Task { await ask() }
                } label: {
                    if isAsking {
                        ProgressView()
                    } else {
                        Label("اسأل الذكاء الاصطناعي", systemImage: "sparkles")
                            .font(.headline)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isAsking)

                if !answer.isEmpty {
                    Text(answer)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .textSelection(.enabled)
                }

                Button("رجوع للترجمة") { onClose() }
                    .font(.footnote)
            }
            .padding()
        }
        .navigationTitle("اسأل عن الشاشة")
        .sheet(isPresented: $showKeySheet) {
            VStack(spacing: 16) {
                Text("مفتاح Gemini")
                    .font(.headline)
                Text("هات مفتاح مجاني من Google AI Studio والصقه هنا مرة واحدة. المفتاح بيتحفظ على موبايلك بس.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                TextField("الصق المفتاح هنا", text: $keyDraft)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("حفظ المفتاح") {
                    APIKeyStore.save(keyDraft)
                    showKeySheet = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .presentationDetents([.medium])
        }
    }

    @MainActor
    private func ask() async {
        isAsking = true
        answer = ""
        do {
            let target = croppedImage() ?? image
            answer = try await GeminiService.ask(image: target, question: question)
        } catch {
            answer = error.localizedDescription
        }
        isAsking = false
    }

    /// Crops the screenshot to the bounding box of the drawn circle,
    /// with a little padding. Returns nil when nothing was circled.
    private func croppedImage() -> UIImage? {
        guard points.count > 2, let cgImage = image.cgImage else { return nil }

        // The drawing view is as wide as the screen content; recompute the
        // scale from the stored points' coordinate space by using the
        // image aspect ratio against the widest point spread is unreliable,
        // so AskView records points in a view whose width equals the
        // displayed image width. We recover that width from the window.
        let viewWidth = UIScreen.main.bounds.width - 32
        let scale = CGFloat(cgImage.width) / max(viewWidth, 1)

        let xs = points.map(\.x)
        let ys = points.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(),
              let minY = ys.min(), let maxY = ys.max() else { return nil }

        let pad: CGFloat = 24
        var rect = CGRect(
            x: (minX - pad) * scale,
            y: (minY - pad) * scale,
            width: (maxX - minX + pad * 2) * scale,
            height: (maxY - minY + pad * 2) * scale
        )
        rect = rect.intersection(CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
        guard rect.width > 40, rect.height > 40,
              let cropped = cgImage.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}

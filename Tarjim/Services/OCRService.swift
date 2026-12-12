import UIKit
import Vision

enum OCRService {
    /// Recognizes text lines and returns each line with its position,
    /// so the translation can be drawn back over the original text.
    static func recognizeText(in image: UIImage) async throws -> [TextBlock] {
        guard let cgImage = image.cgImage else { return [] }
        let imageSize = CGSize(width: cgImage.width, height: cgImage.height)
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let blocks: [TextBlock] = observations.compactMap { observation in
                    guard let candidate = observation.topCandidates(1).first,
                          candidate.confidence > 0.3 else { return nil }
                    let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard text.count > 1 else { return nil }

                    // Vision uses normalized coordinates with a bottom-left origin.
                    let box = observation.boundingBox
                    let rect = CGRect(
                        x: box.minX * imageSize.width,
                        y: (1 - box.maxY) * imageSize.height,
                        width: box.width * imageSize.width,
                        height: box.height * imageSize.height
                    )
                    return TextBlock(
                        originalText: text,
                        translatedText: nil,
                        rect: rect,
                        confidence: candidate.confidence
                    )
                }
                continuation.resume(returning: blocks)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            request.minimumTextHeight = 0.008

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

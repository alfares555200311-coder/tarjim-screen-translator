import CoreGraphics
import Foundation

struct TextBlock: Identifiable {
    let id = UUID()
    let originalText: String
    var translatedText: String?
    /// Rectangle in image coordinates (origin at the top-left).
    let rect: CGRect
    let confidence: Float
}

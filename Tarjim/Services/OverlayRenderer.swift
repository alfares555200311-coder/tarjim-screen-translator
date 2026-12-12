import UIKit

enum OverlayRenderer {
    /// Draws each Arabic translation over the rectangle where the
    /// original text was found, keeping the screen layout recognizable.
    static func render(image: UIImage, blocks: [TextBlock]) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true

        // OCR rectangles are in pixel coordinates; convert to points.
        let scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)

        return renderer.image { _ in
            image.draw(at: .zero)

            for block in blocks {
                guard let translated = block.translatedText,
                      !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }

                var rect = CGRect(
                    x: block.rect.minX / scale,
                    y: block.rect.minY / scale,
                    width: block.rect.width / scale,
                    height: block.rect.height / scale
                ).insetBy(dx: -3, dy: -2)

                // Arabic often needs a little more room than the source line.
                rect.size.width = min(rect.width * 1.15, image.size.width - rect.minX - 4)
                rect.size.height = min(rect.height * 1.35, image.size.height - rect.minY - 4)

                let background = UIBezierPath(roundedRect: rect, cornerRadius: 4)
                UIColor.white.withAlphaComponent(0.94).setFill()
                background.fill()
                UIColor.black.withAlphaComponent(0.12).setStroke()
                background.lineWidth = 0.5
                background.stroke()

                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = .right
                paragraph.lineBreakMode = .byWordWrapping
                paragraph.baseWritingDirection = .rightToLeft

                let textRect = rect.insetBy(dx: 4, dy: 1)
                var fontSize = max(9, min(28, rect.height * 0.68))
                var attributes: [NSAttributedString.Key: Any] = [:]

                while fontSize > 8 {
                    attributes = [
                        .font: UIFont.systemFont(ofSize: fontSize, weight: .semibold),
                        .foregroundColor: UIColor.black,
                        .paragraphStyle: paragraph
                    ]
                    let needed = (translated as NSString).boundingRect(
                        with: CGSize(width: textRect.width, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: attributes,
                        context: nil
                    )
                    if needed.height <= textRect.height + 2 { break }
                    fontSize -= 1
                }

                (translated as NSString).draw(
                    with: textRect,
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes,
                    context: nil
                )
            }
        }
    }
}

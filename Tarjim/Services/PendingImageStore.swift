import Foundation
import UIKit

/// Hands a screenshot from a Shortcuts intent to the app UI, with the
/// mode the shortcut asked for (translate in place, or ask AI about it).
enum PendingImageStore {
    enum Mode: String {
        case translate
        case ask
    }

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("pending-screen.png")
    }

    private static var modeURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("pending-mode.txt")
    }

    static func save(_ data: Data, mode: Mode) throws {
        try data.write(to: fileURL, options: .atomic)
        try mode.rawValue.write(to: modeURL, atomically: true, encoding: .utf8)
    }

    static func loadAndClear() -> (image: UIImage, mode: Mode)? {
        guard let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else { return nil }
        let modeText = (try? String(contentsOf: modeURL, encoding: .utf8)) ?? Mode.translate.rawValue
        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: modeURL)
        return (image, Mode(rawValue: modeText) ?? .translate)
    }
}

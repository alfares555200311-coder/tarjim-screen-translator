import Foundation
import UIKit

/// Hands a screenshot from the Shortcuts intent to the app UI.
enum PendingImageStore {
    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("pending-screen.png")
    }

    static func save(_ data: Data) throws {
        try data.write(to: fileURL, options: .atomic)
    }

    static func loadAndClear() -> UIImage? {
        guard let data = try? Data(contentsOf: fileURL),
              let image = UIImage(data: data) else { return nil }
        try? FileManager.default.removeItem(at: fileURL)
        return image
    }
}

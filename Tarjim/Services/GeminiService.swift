import Foundation
import Security
import UIKit

/// Stores the user's own Gemini API key in the Keychain.
enum APIKeyStore {
    private static let service = "com.ahmed.tarjim.gemini"
    private static let account = "gemini-api-key"

    static func save(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        delete()
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let key = String(data: data, encoding: .utf8) else { return "" }
        return key
    }

    private static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Asks Google Gemini about an image (the part of the screen the user
/// circled), using the user's own free API key from Google AI Studio.
enum GeminiService {
    enum GeminiError: LocalizedError {
        case missingKey
        case badImage
        case http(Int, String)
        case emptyAnswer

        var errorDescription: String? {
            switch self {
            case .missingKey:
                return "لسه ما حطيتش مفتاح Gemini. اضغط زر المفتاح فوق وحطه مرة واحدة."
            case .badImage:
                return "ما قدرتش أجهّز الصورة المحددة."
            case .http(let code, let message):
                return "Gemini رد بخطأ (\(code)): \(message)"
            case .emptyAnswer:
                return "Gemini ما بعتش إجابة. جرّب تاني."
            }
        }
    }

    static var model: String {
        let saved = UserDefaults.standard.string(forKey: "geminiModel") ?? ""
        return saved.isEmpty ? "gemini-2.5-flash" : saved
    }

    static func ask(image: UIImage, question: String) async throws -> String {
        let key = APIKeyStore.load()
        guard !key.isEmpty else { throw GeminiError.missingKey }
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            throw GeminiError.badImage
        }

        let prompt = """
        دي صورة لجزء محدد من شاشة موبايل. جاوب بالعربي المصري البسيط.
        السؤال: \(question)
        """

        let body: [String: Any] = [
            "contents": [[
                "parts": [
                    ["text": prompt],
                    ["inline_data": [
                        "mime_type": "image/jpeg",
                        "data": jpeg.base64EncodedString()
                    ]]
                ]
            ]]
        ]

        var components = URLComponents(
            string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent"
        )!
        components.queryItems = [URLQueryItem(name: "key", value: key)]

        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 60

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        guard statusCode == 200 else {
            let message = ((json?["error"] as? [String: Any])?["message"] as? String)
                ?? String(data: data, encoding: .utf8) ?? ""
            throw GeminiError.http(statusCode, message)
        }

        let candidates = json?["candidates"] as? [[String: Any]]
        let parts = (candidates?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
        let text = parts?.compactMap { $0["text"] as? String }.joined(separator: "\n") ?? ""
        guard !text.isEmpty else { throw GeminiError.emptyAnswer }
        return text
    }
}

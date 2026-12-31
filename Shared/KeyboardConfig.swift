import Foundation
#if canImport(Security)
import Security
#endif

public protocol KeyValueStoring {
    func string(forKey key: String) -> String?
    func set(_ value: String?, forKey key: String)
    func bool(forKey key: String) -> Bool
    func set(_ value: Bool, forKey key: String)
    func object(forKey key: String) -> Any?
}

extension UserDefaults: KeyValueStoring {
    public func set(_ value: String?, forKey key: String) {
        if let value = value {
            self.set(value as Any, forKey: key)
        } else {
            self.removeObject(forKey: key)
        }
    }
}

public protocol SecretStoring {
    func readSecret(account: String) -> String?
    func saveSecret(_ value: String, account: String) -> Bool
    func deleteSecret(account: String)
}

#if canImport(Security) && os(iOS)
public final class KeychainSecretStore: SecretStoring {
    private let service: String

    public init(service: String = "com.local.geminikeyboard.secrets") {
        self.service = service
    }

    public func readSecret(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public func saveSecret(_ value: String, account: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        deleteSecret(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    public func deleteSecret(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
#else
public final class KeychainSecretStore: SecretStoring {
    private var memory: [String: String] = [:]
    public init(service: String = "com.local.geminikeyboard.secrets") {}
    public func readSecret(account: String) -> String? { memory[account] }
    public func saveSecret(_ value: String, account: String) -> Bool {
        memory[account] = value
        return true
    }
    public func deleteSecret(account: String) { memory.removeValue(forKey: account) }
}
#endif

/// Stores keyboard settings locally inside the extension sandbox (zero App Groups required for Free Apple ID).
public final class KeyboardConfigStore {
    public static let availableModels: [String] = [
        "gemini-3.8-flash",
        "gemini-3.8-flash-lite",
        "gemini-flash-latest",
        "gemini-3.5-flash"
    ]

    private static let retiredModels: Set<String> = [
        "gemini-2.5-flash",
        "gemini-2.5-flash-lite",
        "gemini-2.0-flash"
    ]

    private enum Keys {
        static let apiKeyAccount = "gemini_api_key"
        static let apiKeyFallback = "gtk_api_key_fallback"
        static let targetLangCode = "gtk_target_lang_code"
        static let modelName = "gtk_model_name"
        static let tone = "gtk_tone"
        static let autoSwitchBack = "gtk_auto_switch_back"
    }

    private let defaults: KeyValueStoring
    private let secrets: SecretStoring

    public init(
        defaults: KeyValueStoring = UserDefaults.standard,
        secrets: SecretStoring = KeychainSecretStore()
    ) {
        self.defaults = defaults
        self.secrets = secrets
    }

    public var apiKey: String {
        get {
            if let key = secrets.readSecret(account: Keys.apiKeyAccount), !key.isEmpty {
                return key
            }
            return defaults.string(forKey: Keys.apiKeyFallback) ?? ""
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                secrets.deleteSecret(account: Keys.apiKeyAccount)
                defaults.set(nil, forKey: Keys.apiKeyFallback)
            } else {
                let saved = secrets.saveSecret(trimmed, account: Keys.apiKeyAccount)
                if saved {
                    defaults.set(nil, forKey: Keys.apiKeyFallback)
                } else {
                    defaults.set(trimmed, forKey: Keys.apiKeyFallback)
                }
            }
        }
    }

    public var maskedAPIKey: String {
        let key = apiKey
        guard !key.isEmpty else { return "未配置" }
        if key.count <= 10 {
            return String(repeating: "*", count: key.count)
        }
        let prefix = key.prefix(6)
        let suffix = key.suffix(4)
        return "\(prefix)••••\(suffix)"
    }

    public var targetLanguage: LanguageOption {
        get {
            let code = defaults.string(forKey: Keys.targetLangCode) ?? LanguageOption.defaultLanguage.code
            return LanguageOption.find(byCode: code)
        }
        set {
            defaults.set(newValue.code, forKey: Keys.targetLangCode)
        }
    }

    public var modelName: String {
        get {
            let stored = defaults.string(forKey: Keys.modelName) ?? Self.availableModels[0]
            if stored.isEmpty || Self.retiredModels.contains(stored) {
                return Self.availableModels[0]
            }
            return stored
        }
        set {
            let trimmed = Self.sanitizeModelName(newValue) ?? Self.availableModels[0]
            defaults.set(trimmed, forKey: Keys.modelName)
        }
    }

    public static func sanitizeModelName(_ raw: String?) -> String? {
        guard let raw = raw else { return nil }
        var cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "'", with: "")
        if cleaned.hasPrefix("models/") {
            cleaned = String(cleaned.dropFirst("models/".count))
        }
        guard !cleaned.isEmpty, cleaned.count <= 80, !cleaned.contains(" "), !cleaned.contains("\n") else {
            return nil
        }
        return cleaned
    }

    public var tone: TranslationTone {
        get {
            if let raw = defaults.string(forKey: Keys.tone),
               let parsed = TranslationTone(rawValue: raw) {
                return parsed
            }
            return .tradePolite
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.tone)
        }
    }

    public var autoSwitchBackAfterReplace: Bool {
        get {
            if defaults.object(forKey: Keys.autoSwitchBack) == nil {
                return true
            }
            return defaults.bool(forKey: Keys.autoSwitchBack)
        }
        set {
            defaults.set(newValue, forKey: Keys.autoSwitchBack)
        }
    }

    public static func sanitizeImportedAPIKey(_ raw: String?) -> String? {
        guard let raw = raw else { return nil }
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "'", with: "")
        guard cleaned.count >= 16, !cleaned.contains(" "), !cleaned.contains("\n") else {
            return nil
        }
        return cleaned
    }
}

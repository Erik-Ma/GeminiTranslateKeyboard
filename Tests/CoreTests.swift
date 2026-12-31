import Foundation

// MARK: - Minimal zero-dependency test harness (runs on macOS CommandLineTools & GitHub Actions)

var passedTests = 0
var failedTests = 0

func expect(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #file, line: Int = #line) {
    if condition() {
        passedTests += 1
    } else {
        failedTests += 1
        print("❌ FAIL [\(file):\(line)]: \(message)")
    }
}

final class InMemoryDefaults: KeyValueStoring {
    private var map: [String: Any] = [:]
    func string(forKey key: String) -> String? { map[key] as? String }
    func set(_ value: String?, forKey key: String) {
        if let v = value { map[key] = v } else { map.removeValue(forKey: key) }
    }
    func bool(forKey key: String) -> Bool { (map[key] as? Bool) ?? false }
    func set(_ value: Bool, forKey key: String) { map[key] = value }
    func object(forKey key: String) -> Any? { map[key] }
}

final class InMemorySecrets: SecretStoring {
    private var map: [String: String] = [:]
    func readSecret(account: String) -> String? { map[account] }
    func saveSecret(_ value: String, account: String) -> Bool {
        map[account] = value
        return true
    }
    func deleteSecret(account: String) { map.removeValue(forKey: account) }
}

@main
struct CoreTestRunner {
    static func main() {
        runAllTests()
    }
}

func runAllTests() {
// MARK: - Test 1: Language presets & RTL
do {
    expect(LanguageOption.defaultLanguage.code == "ru", "Default language should be Russian (ru)")
    expect(LanguageOption.find(byCode: "ar").isRTL == true, "Arabic should be marked RTL")
    expect(LanguageOption.find(byCode: "ru").isRTL == false, "Russian should be LTR")
    expect(LanguageOption.find(byCode: "unknown").code == "ru", "Unknown code should fallback to default (ru)")
}

// MARK: - Test 2: KeyboardConfigStore & API Key sanitization
do {
    let store = KeyboardConfigStore(defaults: InMemoryDefaults(), secrets: InMemorySecrets())
    expect(store.apiKey.isEmpty, "Initial API key should be empty")
    expect(store.maskedAPIKey == "未配置", "Unconfigured key label")
    expect(store.modelName == "gemini-3.8-flash", "Default model should be gemini-3.8-flash")
    // Verify retired model auto-migration
    let legacyDefaults = InMemoryDefaults()
    legacyDefaults.set("gemini-2.5-flash", forKey: "gtk_model_name")
    let migratedStore = KeyboardConfigStore(defaults: legacyDefaults, secrets: InMemorySecrets())
    expect(migratedStore.modelName == "gemini-3.8-flash", "Retired 2.5 flash should auto-migrate to 3.8 flash")
    expect(KeyboardConfigStore.sanitizeModelName("  models/gemini-3.8-flash \n") == "gemini-3.8-flash", "Model sanitizer should strip models/ prefix")
    expect(KeyboardConfigStore.sanitizeModelName("bad model name") == nil, "Model sanitizer should reject spaces")
    expect(store.tone == .tradePolite, "Default tone should be tradePolite")
    expect(store.autoSwitchBackAfterReplace == true, "Auto switch back should default to true")

    let cleanKey = KeyboardConfigStore.sanitizeImportedAPIKey("  \"AIzaSyTestKey1234567890\" \n")
    expect(cleanKey == "AIzaSyTestKey1234567890", "Sanitizer should trim quotes and whitespace")
    expect(KeyboardConfigStore.sanitizeImportedAPIKey("short") == nil, "Short string must be rejected")
    expect(KeyboardConfigStore.sanitizeImportedAPIKey("has spaces inside key 123456") == nil, "Spaces must be rejected")

    store.apiKey = cleanKey ?? ""
    expect(store.apiKey == "AIzaSyTestKey1234567890", "Stored API key should round-trip")
    expect(store.maskedAPIKey == "AIzaSy••••7890", "Masked API key format check")

    store.targetLanguage = LanguageOption.find(byCode: "ar")
    expect(store.targetLanguage.code == "ar", "Selected language should persist")

    store.autoSwitchBackAfterReplace = false
    expect(store.autoSwitchBackAfterReplace == false, "Auto switch back toggle should persist")
}

// MARK: - Test 3: Gemini request builder (header auth + JSON mode)
do {
    do {
        _ = try GeminiService.buildRequest(prompt: "hi", apiKey: "   ", model: "gemini-2.5-flash")
        expect(false, "Empty API key must throw missingAPIKey")
    } catch let err as GeminiError {
        expect(err == .missingAPIKey, "Expected missingAPIKey error")
    } catch {
        expect(false, "Unexpected error type: \(error)")
    }

    let prompt = GeminiService.buildOutgoingPrompt(
        sourceText: "运费 1250 美元，周一装柜",
        targetLanguage: LanguageOption.find(byCode: "ru"),
        tone: .tradePolite
    )
    expect(prompt.contains("俄语"), "Prompt should mention target language")
    expect(prompt.contains("1250"), "Prompt should contain source numbers")

    let req = try GeminiService.buildRequest(
        prompt: prompt,
        apiKey: "AIzaSySecretTestKey12345",
        model: "gemini-3.8-flash"
    )
    expect(req.httpMethod == "POST", "HTTP method must be POST")
    expect(req.value(forHTTPHeaderField: "x-goog-api-key") == "AIzaSySecretTestKey12345", "API key must be in x-goog-api-key header")
    expect(!(req.url?.absoluteString.contains("AIzaSySecretTestKey12345") ?? true), "API key must NOT appear in URL query string")

    if let body = req.httpBody,
       let json = try JSONSerialization.jsonObject(with: body, options: []) as? [String: Any],
       let genCfg = json["generationConfig"] as? [String: Any] {
        expect((genCfg["responseMimeType"] as? String) == "application/json", "Must request application/json output")
    } else {
        expect(false, "Request body must be valid JSON with generationConfig")
    }
} catch {
    expect(false, "Test 3 threw unexpectedly: \(error)")
}

// MARK: - Test 4: Gemini response parsing (plain JSON + fenced JSON + error extraction)
do {
    let directJSON = #"{"out":"Добрый день, стоимость доставки 1250 USD.","back":"您好，运费为 1250 美元。"}"#
    let parsed1 = try GeminiService.parseTranslationJSON(directJSON)
    expect(parsed1.out == "Добрый день, стоимость доставки 1250 USD.", "Direct JSON out parsed")
    expect(parsed1.back == "您好，运费为 1250 美元。", "Direct JSON back parsed")

    let fencedJSON = """
    ```json
    {"out": "البحري جيد", "back": "海运很好"}
    ```
    """
    let parsed2 = try GeminiService.parseTranslationJSON(fencedJSON)
    expect(parsed2.out == "البحري جيد", "Fenced JSON out parsed")
    expect(parsed2.back == "海运很好", "Fenced JSON back parsed")

    let envelope: [String: Any] = [
        "candidates": [
            [
                "content": [
                    "parts": [
                        ["text": directJSON]
                    ]
                ]
            ]
        ]
    ]
    let envelopeData = try JSONSerialization.data(withJSONObject: envelope, options: [])
    let parsed3 = try GeminiService.parseGeminiAPIResponse(envelopeData)
    expect(parsed3 == parsed1, "Full Gemini API envelope should parse cleanly")

    let errPayload = #"{"error":{"code":429,"message":"Resource exhausted"}}"#.data(using: .utf8)!
    expect(GeminiService.extractAPIErrorMessage(from: errPayload) == "Resource exhausted", "Error message extraction")
    expect(GeminiError.httpError(429, "x").userMessage.contains("429"), "429 message should explain rate limit")

    let modelsPayload = #"""
    {
      "models": [
        {"name": "models/embedding-001", "supportedGenerationMethods": ["embedContent"]},
        {"name": "models/gemini-3.5-pro", "supportedGenerationMethods": ["generateContent"]},
        {"name": "models/gemini-3.8-flash", "supportedGenerationMethods": ["generateContent"]},
        {"name": "models/gemini-3.5-flash", "supportedGenerationMethods": ["generateContent"]}
      ]
    }
    """#.data(using: .utf8)!
    let parsedModels = try GeminiService.parseAvailableModelsResponse(modelsPayload)
    expect(parsedModels == ["gemini-3.8-flash", "gemini-3.5-flash", "gemini-3.5-pro"], "Available models should filter generateContent and prioritize newest flash first")
} catch {
    expect(false, "Test 4 threw unexpectedly: \(error)")
}

// MARK: - Test 5: TextReplacementHelper (grapheme count, selection precedence, RTL detection)
do {
    let selected = TextReplacementHelper.extract(selectedText: "海运报价", beforeInput: "前面的字海运报价")
    expect(selected?.isSelection == true, "Selected text should take priority")
    expect(selected?.text == "海运报价", "Selected text value")
    expect(selected?.deleteCountBeforeCursor == 0, "Selected text replacement needs 0 manual backspaces")

    let before = TextReplacementHelper.extract(selectedText: nil, beforeInput: "你好🙂俄语")
    expect(before?.isSelection == false, "Should fallback to beforeInput")
    expect(before?.deleteCountBeforeCursor == 5, "Grapheme count for '你好🙂俄语' must be 5 (not UTF-16 length)")

    expect(TextReplacementHelper.extract(selectedText: "   ", beforeInput: "\n ") == nil, "Whitespace-only should return nil")
    expect(TextReplacementHelper.containsRTLCharacters("البحري جيد") == true, "Arabic detected as RTL")
    expect(TextReplacementHelper.containsRTLCharacters("Добрый день") == false, "Russian is not RTL")
    expect(TextReplacementHelper.containsRTLCharacters("海运很好") == false, "Chinese is not RTL")
}

print("Swift Core Tests Summary: \(passedTests) passed, \(failedTests) failed")
if failedTests > 0 {
    exit(1)
}
}

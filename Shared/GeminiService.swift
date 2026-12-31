import Foundation

public struct TranslationResult: Equatable, Codable {
    public let out: String
    public let back: String

    public init(out: String, back: String) {
        self.out = out
        self.back = back
    }
}

public enum GeminiError: Error, Equatable {
    case missingAPIKey
    case emptyInput
    case invalidURL
    case networkFailure(String)
    case httpError(Int, String)
    case emptyResponse
    case invalidResponseFormat(String)

    public var userMessage: String {
        switch self {
        case .missingAPIKey:
            return "尚未配置 API Key，请点右上角 ⚙ 从剪贴板导入你的 Gemini API Key。"
        case .emptyInput:
            return "输入框里还没有文字，请先切回中文键盘打字后再点翻译。"
        case .invalidURL:
            return "模型名称格式异常，请在设置中重新选择模型。"
        case .networkFailure(let detail):
            return "网络请求失败（请确认已开启键盘「允许完全访问」及代理网络正常）：\(detail)"
        case .httpError(let code, let detail):
            if code == 400 || code == 401 || code == 403 {
                return "API Key 无效或无权限（HTTP \(code)），请核对 Key 是否复制完整。"
            }
            if code == 404 {
                return "所选模型暂不可用（HTTP 404），请在 ⚙ 设置中切换其他 Gemini 模型。"
            }
            if code == 429 {
                return "Gemini 免费额度触发频率限制（HTTP 429），请等几秒再试。"
            }
            return "Gemini 接口返回错误（HTTP \(code)）：\(detail)"
        case .emptyResponse:
            return "Gemini 返回了空内容，请重试一次。"
        case .invalidResponseFormat(let raw):
            let preview = String(raw.prefix(60))
            return "返回格式解析失败：\(preview)"
        }
    }
}

public final class GeminiService {
    private let session: URLSession

    public init(session: URLSession? = nil) {
        if let session = session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 20
            config.timeoutIntervalForResource = 25
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config)
        }
    }

    public static func buildOutgoingPrompt(
        sourceText: String,
        targetLanguage: LanguageOption,
        tone: TranslationTone
    ) -> String {
        return """
        你是专业的外贸和国际物流客服翻译专家。请把下方中文内容翻译为「\(targetLanguage.chineseName)（\(targetLanguage.englishName)）」。

        要求：
        1. 语气风格：\(tone.promptGuidance)
        2. 严格保留原文中的所有数字、金额、币种、日期、时间、柜型、件数、单号、公司名与专有名词，绝对不可擅自增删或改错。
        3. 如果原文中已经包含目标语言或混合中英文，请整理为自然连贯的目标语言。
        4. 仅输出严格合法的 JSON 对象，不要包含 Markdown 代码块或任何额外解释，字段固定为：
        {"out":"最终发送给客户的纯\(targetLanguage.chineseName)译文","back":"将out直译回简体中文，用于发前核对意思是否准确"}

        待翻译内容：
        \(sourceText)
        """
    }

    public static func buildIncomingToChinesePrompt(sourceText: String) -> String {
        return """
        你是专业的外贸和国际物流翻译专家。请把下方客户发来的外语内容准确翻译为自然易懂的简体中文，严格保留数字、金额、日期和单号。
        仅输出严格合法的 JSON 对象，不要包含 Markdown 代码块或任何额外解释：
        {"out":"简体中文译文","back":"识别到的客户源语种名称（如：俄语、阿拉伯语、英语）"}

        待翻译内容：
        \(sourceText)
        """
    }

    public static func buildRequest(
        prompt: String,
        apiKey: String,
        model: String
    ) throws -> URLRequest {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }
        let safeModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !safeModel.isEmpty,
              let encodedModel = safeModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent") else {
            throw GeminiError.invalidURL
        }

        let part: [String: Any] = ["text": prompt]
        let contentObj: [String: Any] = [
            "role": "user",
            "parts": [part]
        ]
        let generationConfig: [String: Any] = [
            "responseMimeType": "application/json",
            "temperature": 0.3
        ]
        let payload: [String: Any] = [
            "contents": [contentObj],
            "generationConfig": generationConfig
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        return request
    }

    public static func parseGeminiAPIResponse(_ data: Data) throws -> TranslationResult {
        guard let root = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first,
              let content = firstCandidate["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw GeminiError.emptyResponse
        }

        let rawText = parts
            .compactMap { $0["text"] as? String }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !rawText.isEmpty else {
            throw GeminiError.emptyResponse
        }

        return try parseTranslationJSON(rawText)
    }

    public static func parseTranslationJSON(_ rawText: String) throws -> TranslationResult {
        var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip ```json ... ``` fences if returned despite responseMimeType
        if cleaned.hasPrefix("```") {
            if let firstNewline = cleaned.firstIndex(of: "\n") {
                cleaned = String(cleaned[cleaned.index(after: firstNewline)...])
            }
            if cleaned.hasSuffix("```") {
                cleaned = String(cleaned.dropLast(3))
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Extract outermost JSON object if wrapped by stray prose
        if let start = cleaned.firstIndex(of: "{"),
           let end = cleaned.lastIndex(of: "}"),
           start <= end {
            cleaned = String(cleaned[start...end])
        }

        guard let jsonData = cleaned.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [String: Any],
              let outText = dict["out"] as? String else {
            throw GeminiError.invalidResponseFormat(rawText)
        }

        let trimmedOut = outText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOut.isEmpty else {
            throw GeminiError.emptyResponse
        }
        let backText = (dict["back"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return TranslationResult(out: trimmedOut, back: backText)
    }

    public static func extractAPIErrorMessage(from data: Data) -> String {
        if let root = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
           let error = root["error"] as? [String: Any],
           let message = error["message"] as? String {
            return message
        }
        return String(data: data, encoding: .utf8)?.prefix(120).description ?? "未知错误"
    }

    public func translateOutgoing(
        text: String,
        targetLanguage: LanguageOption,
        tone: TranslationTone,
        apiKey: String,
        model: String,
        completion: @escaping (Result<TranslationResult, GeminiError>) -> Void
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.emptyInput))
            return
        }
        let prompt = Self.buildOutgoingPrompt(
            sourceText: trimmed,
            targetLanguage: targetLanguage,
            tone: tone
        )
        execute(prompt: prompt, apiKey: apiKey, model: model, completion: completion)
    }

    public func translateClipboardToChinese(
        text: String,
        apiKey: String,
        model: String,
        completion: @escaping (Result<TranslationResult, GeminiError>) -> Void
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.emptyInput))
            return
        }
        let prompt = Self.buildIncomingToChinesePrompt(sourceText: trimmed)
        execute(prompt: prompt, apiKey: apiKey, model: model, completion: completion)
    }

    public static func buildListModelsRequest(apiKey: String) throws -> URLRequest {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?pageSize=100") else {
            throw GeminiError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        return request
    }

    public static func parseAvailableModelsResponse(_ data: Data) throws -> [String] {
        guard let root = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
              let models = root["models"] as? [[String: Any]] else {
            throw GeminiError.emptyResponse
        }

        var result: [String] = []
        for item in models {
            guard let fullName = item["name"] as? String else { continue }
            let methods = item["supportedGenerationMethods"] as? [String] ?? []
            guard methods.contains("generateContent") else { continue }
            let shortName = fullName.hasPrefix("models/")
                ? String(fullName.dropFirst("models/".count))
                : fullName
            let lower = shortName.lowercased()
            guard lower.contains("gemini") else { continue }
            if !result.contains(shortName) {
                result.append(shortName)
            }
        }

        // Prioritize flash models at the front, newest version numbers first
        return result.sorted { lhs, rhs in
            let lFlash = lhs.lowercased().contains("flash")
            let rFlash = rhs.lowercased().contains("flash")
            if lFlash != rFlash { return lFlash }
            return lhs.localizedStandardCompare(rhs) == .orderedDescending
        }
    }

    public func fetchAvailableModels(
        apiKey: String,
        completion: @escaping (Result<[String], GeminiError>) -> Void
    ) {
        let request: URLRequest
        do {
            request = try Self.buildListModelsRequest(apiKey: apiKey)
        } catch let err as GeminiError {
            completion(.failure(err))
            return
        } catch {
            completion(.failure(.networkFailure(error.localizedDescription)))
            return
        }

        let task = session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.networkFailure(error.localizedDescription)))
                return
            }
            guard let http = response as? HTTPURLResponse, let data = data else {
                completion(.failure(.emptyResponse))
                return
            }
            guard (200...299).contains(http.statusCode) else {
                let message = Self.extractAPIErrorMessage(from: data)
                completion(.failure(.httpError(http.statusCode, message)))
                return
            }
            do {
                let list = try Self.parseAvailableModelsResponse(data)
                if list.isEmpty {
                    completion(.failure(.emptyResponse))
                } else {
                    completion(.success(list))
                }
            } catch let err as GeminiError {
                completion(.failure(err))
            } catch {
                completion(.failure(.invalidResponseFormat(error.localizedDescription)))
            }
        }
        task.resume()
    }

    public func testConnection(
        apiKey: String,
        model: String,
        completion: @escaping (Result<TranslationResult, GeminiError>) -> Void
    ) {
        let prompt = Self.buildOutgoingPrompt(
            sourceText: "你好，请稍等",
            targetLanguage: LanguageOption.defaultLanguage,
            tone: .tradePolite
        )
        execute(prompt: prompt, apiKey: apiKey, model: model, completion: completion)
    }

    private func execute(
        prompt: String,
        apiKey: String,
        model: String,
        completion: @escaping (Result<TranslationResult, GeminiError>) -> Void
    ) {
        let request: URLRequest
        do {
            request = try Self.buildRequest(prompt: prompt, apiKey: apiKey, model: model)
        } catch let err as GeminiError {
            completion(.failure(err))
            return
        } catch {
            completion(.failure(.networkFailure(error.localizedDescription)))
            return
        }

        let task = session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.networkFailure(error.localizedDescription)))
                return
            }

            guard let http = response as? HTTPURLResponse, let data = data else {
                completion(.failure(.emptyResponse))
                return
            }

            guard (200...299).contains(http.statusCode) else {
                let message = Self.extractAPIErrorMessage(from: data)
                completion(.failure(.httpError(http.statusCode, message)))
                return
            }

            do {
                let result = try Self.parseGeminiAPIResponse(data)
                completion(.success(result))
            } catch let err as GeminiError {
                completion(.failure(err))
            } catch {
                completion(.failure(.invalidResponseFormat(error.localizedDescription)))
            }
        }
        task.resume()
    }
}

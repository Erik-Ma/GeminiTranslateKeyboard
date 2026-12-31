import Foundation

public struct LanguageOption: Identifiable, Equatable, Codable, Hashable {
    public let code: String
    public let chineseName: String
    public let englishName: String
    public let shortLabel: String
    public let isRTL: Bool

    public var id: String { code }

    public init(
        code: String,
        chineseName: String,
        englishName: String,
        shortLabel: String,
        isRTL: Bool = false
    ) {
        self.code = code
        self.chineseName = chineseName
        self.englishName = englishName
        self.shortLabel = shortLabel
        self.isRTL = isRTL
    }

    public static let presets: [LanguageOption] = [
        LanguageOption(code: "ru", chineseName: "俄语", englishName: "Russian", shortLabel: "俄语"),
        LanguageOption(code: "ar", chineseName: "阿拉伯语", englishName: "Arabic", shortLabel: "阿语", isRTL: true),
        LanguageOption(code: "en", chineseName: "英语", englishName: "English", shortLabel: "英语"),
        LanguageOption(code: "es", chineseName: "西班牙语", englishName: "Spanish", shortLabel: "西语"),
        LanguageOption(code: "fr", chineseName: "法语", englishName: "French", shortLabel: "法语"),
        LanguageOption(code: "pt", chineseName: "葡萄牙语", englishName: "Portuguese", shortLabel: "葡语"),
        LanguageOption(code: "de", chineseName: "德语", englishName: "German", shortLabel: "德语"),
        LanguageOption(code: "tr", chineseName: "土耳其语", englishName: "Turkish", shortLabel: "土语"),
        LanguageOption(code: "id", chineseName: "印尼语", englishName: "Indonesian", shortLabel: "印尼"),
        LanguageOption(code: "vi", chineseName: "越南语", englishName: "Vietnamese", shortLabel: "越语"),
        LanguageOption(code: "th", chineseName: "泰语", englishName: "Thai", shortLabel: "泰语"),
        LanguageOption(code: "ja", chineseName: "日语", englishName: "Japanese", shortLabel: "日语"),
        LanguageOption(code: "ko", chineseName: "韩语", englishName: "Korean", shortLabel: "韩语")
    ]

    public static let defaultLanguage: LanguageOption = presets[0]

    public static func find(byCode code: String) -> LanguageOption {
        presets.first(where: { $0.code == code }) ?? defaultLanguage
    }
}

public enum TranslationTone: String, CaseIterable, Codable {
    case tradePolite = "trade_polite"
    case conciseDirect = "concise_direct"
    case friendlyWarm = "friendly_warm"

    public var displayName: String {
        switch self {
        case .tradePolite: return "外贸礼貌"
        case .conciseDirect: return "简洁直接"
        case .friendlyWarm: return "熟客亲切"
        }
    }

    public var promptGuidance: String {
        switch self {
        case .tradePolite:
            return "专业、礼貌、自然地道的外贸与国际物流商务沟通口吻，符合 WhatsApp 日常聊天习惯，不要过于生硬书面化。"
        case .conciseDirect:
            return "简洁清晰、专业直接的商务口吻，适合报价、确认货期、核对单号和物流进度。"
        case .friendlyWarm:
            return "友好热情、自然随和的熟客沟通口吻，拉近距离但依然保持专业礼貌。"
        }
    }
}

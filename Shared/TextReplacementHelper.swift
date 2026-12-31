import Foundation

public struct InputExtraction: Equatable {
    public let text: String
    public let isSelection: Bool
    public let deleteCountBeforeCursor: Int

    public init(text: String, isSelection: Bool, deleteCountBeforeCursor: Int) {
        self.text = text
        self.isSelection = isSelection
        self.deleteCountBeforeCursor = deleteCountBeforeCursor
    }
}

public enum TextReplacementHelper {
    /// Extracts the text to translate from UITextDocumentProxy contexts.
    /// Prefers selectedText if the user explicitly highlighted text; otherwise uses documentContextBeforeInput.
    public static func extract(
        selectedText: String?,
        beforeInput: String?
    ) -> InputExtraction? {
        if let selected = selectedText,
           !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return InputExtraction(
                text: selected,
                isSelection: true,
                deleteCountBeforeCursor: 0
            )
        }

        if let before = beforeInput,
           !before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return InputExtraction(
                text: before,
                isSelection: false,
                deleteCountBeforeCursor: before.count
            )
        }

        return nil
    }

    public static func containsRTLCharacters(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            let v = scalar.value
            // Arabic, Syriac, Arabic Supplement, Hebrew, Arabic Presentation Forms
            if (0x0590...0x05FF).contains(v) ||
                (0x0600...0x06FF).contains(v) ||
                (0x0750...0x077F).contains(v) ||
                (0xFB50...0xFDFF).contains(v) ||
                (0xFE70...0xFEFF).contains(v) {
                return true
            }
        }
        return false
    }
}

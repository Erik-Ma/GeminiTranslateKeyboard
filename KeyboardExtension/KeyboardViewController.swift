import UIKit

final class KeyboardViewController: UIInputViewController {
    private let config = KeyboardConfigStore()
    private let gemini = GeminiService()

    private let rootStack = UIStackView()
    private let langScrollView = UIScrollView()
    private let langStack = UIStackView()
    private var langButtons: [String: UIButton] = [:]

    private let previewCard = UIView()
    private let previewScroll = UIScrollView()
    private let previewStack = UIStackView()
    private let statusHintLabel = UILabel()
    private let outTextLabel = UILabel()
    private let dividerView = UIView()
    private let backTextLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)

    private let idleActionsStack = UIStackView()
    private let previewActionsStack = UIStackView()
    private let translatePreviewButton = UIButton(type: .system)
    private let expressReplaceButton = UIButton(type: .system)
    private let confirmReplaceButton = UIButton(type: .system)
    private let retryButton = UIButton(type: .system)
    private let cancelPreviewButton = UIButton(type: .system)

    private let utilityRow = UIStackView()
    private var settingsOverlay: SettingsOverlayView?

    private var currentExtraction: InputExtraction?
    private var pendingResult: TranslationResult?
    private var isLoading = false

    override func viewDidLoad() {
        super.viewDidLoad()
        setupHeight()
        setupUI()
        updateLanguageButtonStyles()
        refreshIdlePreviewFromInputBox()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !isLoading && pendingResult == nil {
            refreshIdlePreviewFromInputBox()
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if !isLoading && pendingResult == nil {
            refreshIdlePreviewFromInputBox()
        }
    }

    private func setupHeight() {
        let heightConstraint = view.heightAnchor.constraint(equalToConstant: 276)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true
    }

    private func setupUI() {
        view.backgroundColor = .secondarySystemBackground

        rootStack.axis = .vertical
        rootStack.spacing = 8
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])

        setupTopBar()
        setupPreviewCard()
        setupMainActionButtons()
        setupUtilityRow()
    }

    private func setupTopBar() {
        let topBar = UIStackView()
        topBar.axis = .horizontal
        topBar.alignment = .center
        topBar.spacing = 6
        topBar.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let globeBtn = UIButton(type: .system)
        globeBtn.setTitle("🌐", for: .normal)
        globeBtn.titleLabel?.font = .systemFont(ofSize: 17)
        globeBtn.backgroundColor = .systemBackground
        globeBtn.layer.cornerRadius = 8
        globeBtn.widthAnchor.constraint(equalToConstant: 36).isActive = true
        globeBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        globeBtn.addTarget(self, action: #selector(handleSwitchKeyboard), for: .touchUpInside)

        langScrollView.showsHorizontalScrollIndicator = false
        langScrollView.alwaysBounceHorizontal = true
        langScrollView.heightAnchor.constraint(equalToConstant: 32).isActive = true

        langStack.axis = .horizontal
        langStack.spacing = 6
        langStack.translatesAutoresizingMaskIntoConstraints = false
        langScrollView.addSubview(langStack)

        NSLayoutConstraint.activate([
            langStack.topAnchor.constraint(equalTo: langScrollView.contentLayoutGuide.topAnchor),
            langStack.bottomAnchor.constraint(equalTo: langScrollView.contentLayoutGuide.bottomAnchor),
            langStack.leadingAnchor.constraint(equalTo: langScrollView.contentLayoutGuide.leadingAnchor),
            langStack.trailingAnchor.constraint(equalTo: langScrollView.contentLayoutGuide.trailingAnchor),
            langStack.heightAnchor.constraint(equalTo: langScrollView.frameLayoutGuide.heightAnchor)
        ])

        for lang in LanguageOption.presets {
            let btn = UIButton(type: .system)
            btn.setTitle(lang.shortLabel, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
            btn.layer.cornerRadius = 8
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            btn.accessibilityIdentifier = lang.code
            btn.addTarget(self, action: #selector(handleSelectLanguage(_:)), for: .touchUpInside)
            langStack.addArrangedSubview(btn)
            langButtons[lang.code] = btn
        }

        let settingsBtn = UIButton(type: .system)
        settingsBtn.setTitle("⚙", for: .normal)
        settingsBtn.titleLabel?.font = .systemFont(ofSize: 17)
        settingsBtn.backgroundColor = .systemBackground
        settingsBtn.setTitleColor(.label, for: .normal)
        settingsBtn.layer.cornerRadius = 8
        settingsBtn.widthAnchor.constraint(equalToConstant: 36).isActive = true
        settingsBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        settingsBtn.addTarget(self, action: #selector(handleOpenSettings), for: .touchUpInside)

        topBar.addArrangedSubview(globeBtn)
        topBar.addArrangedSubview(langScrollView)
        topBar.addArrangedSubview(settingsBtn)

        rootStack.addArrangedSubview(topBar)
    }

    private func setupPreviewCard() {
        previewCard.backgroundColor = .systemBackground
        previewCard.layer.cornerRadius = 12
        previewCard.layer.borderWidth = 0.5
        previewCard.layer.borderColor = UIColor.separator.cgColor

        previewScroll.translatesAutoresizingMaskIntoConstraints = false
        previewScroll.alwaysBounceVertical = true
        previewCard.addSubview(previewScroll)

        previewStack.axis = .vertical
        previewStack.spacing = 6
        previewStack.translatesAutoresizingMaskIntoConstraints = false
        previewScroll.addSubview(previewStack)

        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        previewCard.addSubview(spinner)

        NSLayoutConstraint.activate([
            previewScroll.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 8),
            previewScroll.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 10),
            previewScroll.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -10),
            previewScroll.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -8),

            previewStack.topAnchor.constraint(equalTo: previewScroll.contentLayoutGuide.topAnchor),
            previewStack.leadingAnchor.constraint(equalTo: previewScroll.frameLayoutGuide.leadingAnchor),
            previewStack.trailingAnchor.constraint(equalTo: previewScroll.frameLayoutGuide.trailingAnchor),
            previewStack.bottomAnchor.constraint(equalTo: previewScroll.contentLayoutGuide.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: previewCard.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: previewCard.centerYAnchor)
        ])

        statusHintLabel.font = .systemFont(ofSize: 13)
        statusHintLabel.textColor = .secondaryLabel
        statusHintLabel.numberOfLines = 0

        outTextLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        outTextLabel.textColor = .label
        outTextLabel.numberOfLines = 0
        outTextLabel.isHidden = true

        dividerView.backgroundColor = .separator
        dividerView.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        dividerView.isHidden = true

        backTextLabel.font = .systemFont(ofSize: 12.5)
        backTextLabel.textColor = .secondaryLabel
        backTextLabel.numberOfLines = 0
        backTextLabel.isHidden = true

        previewStack.addArrangedSubview(statusHintLabel)
        previewStack.addArrangedSubview(outTextLabel)
        previewStack.addArrangedSubview(dividerView)
        previewStack.addArrangedSubview(backTextLabel)

        rootStack.addArrangedSubview(previewCard)
    }

    private func setupMainActionButtons() {
        idleActionsStack.axis = .horizontal
        idleActionsStack.spacing = 8
        idleActionsStack.distribution = .fillEqually
        idleActionsStack.heightAnchor.constraint(equalToConstant: 44).isActive = true

        stylePrimaryButton(translatePreviewButton, title: "✨ 翻译预览（防错）", bg: .systemBlue, fg: .white)
        translatePreviewButton.addTarget(self, action: #selector(handleTranslatePreview), for: .touchUpInside)

        stylePrimaryButton(expressReplaceButton, title: "⚡ 一键译并替换", bg: .systemGreen, fg: .white)
        expressReplaceButton.addTarget(self, action: #selector(handleExpressReplace), for: .touchUpInside)

        idleActionsStack.addArrangedSubview(translatePreviewButton)
        idleActionsStack.addArrangedSubview(expressReplaceButton)

        previewActionsStack.axis = .horizontal
        previewActionsStack.spacing = 8
        previewActionsStack.distribution = .fillProportionally
        previewActionsStack.heightAnchor.constraint(equalToConstant: 44).isActive = true
        previewActionsStack.isHidden = true

        stylePrimaryButton(confirmReplaceButton, title: "✅ 替换上屏", bg: .systemGreen, fg: .white)
        confirmReplaceButton.addTarget(self, action: #selector(handleConfirmReplace), for: .touchUpInside)

        stylePrimaryButton(retryButton, title: "🔄 重翻", bg: .systemBlue.withAlphaComponent(0.15), fg: .systemBlue)
        retryButton.addTarget(self, action: #selector(handleTranslatePreview), for: .touchUpInside)

        stylePrimaryButton(cancelPreviewButton, title: "取消", bg: .systemGray5, fg: .label)
        cancelPreviewButton.addTarget(self, action: #selector(handleCancelPreview), for: .touchUpInside)

        previewActionsStack.addArrangedSubview(confirmReplaceButton)
        previewActionsStack.addArrangedSubview(retryButton)
        previewActionsStack.addArrangedSubview(cancelPreviewButton)

        rootStack.addArrangedSubview(idleActionsStack)
        rootStack.addArrangedSubview(previewActionsStack)
    }

    private func setupUtilityRow() {
        utilityRow.axis = .horizontal
        utilityRow.spacing = 6
        utilityRow.distribution = .fillProportionally
        utilityRow.heightAnchor.constraint(equalToConstant: 34).isActive = true

        let clipBtn = makeUtilityButton(title: "📋 译剪贴板(外→中)")
        clipBtn.addTarget(self, action: #selector(handleTranslateClipboard), for: .touchUpInside)

        let backToCnBtn = makeUtilityButton(title: "切回中文键盘")
        backToCnBtn.addTarget(self, action: #selector(handleSwitchKeyboard), for: .touchUpInside)

        let deleteBtn = makeUtilityButton(title: "⌫ 删字")
        deleteBtn.addTarget(self, action: #selector(handleDeleteBackward), for: .touchUpInside)

        utilityRow.addArrangedSubview(clipBtn)
        utilityRow.addArrangedSubview(backToCnBtn)
        utilityRow.addArrangedSubview(deleteBtn)

        rootStack.addArrangedSubview(utilityRow)
    }

    private func stylePrimaryButton(_ btn: UIButton, title: String, bg: UIColor, fg: UIColor) {
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        btn.backgroundColor = bg
        btn.setTitleColor(fg, for: .normal)
        btn.layer.cornerRadius = 10
    }

    private func makeUtilityButton(title: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        btn.backgroundColor = .systemBackground
        btn.setTitleColor(.label, for: .normal)
        btn.layer.cornerRadius = 8
        return btn
    }

    private func updateLanguageButtonStyles() {
        let selected = config.targetLanguage
        for (code, btn) in langButtons {
            let isSelected = (code == selected.code)
            btn.backgroundColor = isSelected ? .systemBlue : .systemBackground
            btn.setTitleColor(isSelected ? .white : .label, for: .normal)
        }
        translatePreviewButton.setTitle("✨ 译成\(selected.shortLabel)预览", for: .normal)
        expressReplaceButton.setTitle("⚡ 一键译成\(selected.shortLabel)", for: .normal)
    }

    private func refreshIdlePreviewFromInputBox() {
        pendingResult = nil
        idleActionsStack.isHidden = false
        previewActionsStack.isHidden = true
        outTextLabel.isHidden = true
        dividerView.isHidden = true
        backTextLabel.isHidden = true
        statusHintLabel.isHidden = false

        if !hasFullAccess {
            statusHintLabel.textColor = .systemOrange
            statusHintLabel.text = "⚠️ 请先在 iPhone「设置 → 通用 → 键盘 → Gemini 翻译键盘」里打开【允许完全访问】，否则无法联网调用 Gemini API。"
            return
        }

        if config.apiKey.isEmpty {
            statusHintLabel.textColor = .systemOrange
            statusHintLabel.text = "🔑 尚未配置 Gemini API Key：请先复制 Key，然后点右上角 ⚙ →「从剪贴板导入 Key」。"
            return
        }

        let extracted = extractCurrentInput()
        currentExtraction = extracted

        if let extracted = extracted {
            statusHintLabel.textColor = .label
            let tag = extracted.isSelection ? "已选中文本" : "已读取输入框"
            statusHintLabel.text = "📝 \(tag)（目标：\(config.targetLanguage.chineseName) · \(config.tone.displayName)）：\n\(extracted.text)"
        } else {
            statusHintLabel.textColor = .secondaryLabel
            statusHintLabel.text = "先用系统中文键盘在 WhatsApp 输入框打完中文，再切到这里点击下方「译成\(config.targetLanguage.shortLabel)」。"
        }
    }

    private func extractCurrentInput() -> InputExtraction? {
        return TextReplacementHelper.extract(
            selectedText: textDocumentProxy.selectedText,
            beforeInput: textDocumentProxy.documentContextBeforeInput
        )
    }

    private func setLoading(_ loading: Bool, message: String? = nil) {
        isLoading = loading
        translatePreviewButton.isEnabled = !loading
        expressReplaceButton.isEnabled = !loading
        confirmReplaceButton.isEnabled = !loading
        retryButton.isEnabled = !loading

        if loading {
            spinner.startAnimating()
            outTextLabel.isHidden = true
            dividerView.isHidden = true
            backTextLabel.isHidden = true
            statusHintLabel.isHidden = false
            statusHintLabel.textColor = .secondaryLabel
            statusHintLabel.text = message ?? "Gemini 正在翻译..."
        } else {
            spinner.stopAnimating()
        }
    }

    private func showResultCard(
        result: TranslationResult,
        targetLang: LanguageOption?,
        backPrefix: String,
        allowReplace: Bool
    ) {
        statusHintLabel.isHidden = true
        outTextLabel.isHidden = false
        outTextLabel.text = result.out

        let isRTL = (targetLang?.isRTL ?? false) || TextReplacementHelper.containsRTLCharacters(result.out)
        outTextLabel.textAlignment = isRTL ? .right : .left
        outTextLabel.semanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight

        if !result.back.isEmpty {
            dividerView.isHidden = false
            backTextLabel.isHidden = false
            backTextLabel.text = "\(backPrefix)\(result.back)"
            backTextLabel.textAlignment = .left
        } else {
            dividerView.isHidden = true
            backTextLabel.isHidden = true
        }

        if allowReplace {
            pendingResult = result
            idleActionsStack.isHidden = true
            previewActionsStack.isHidden = false
        } else {
            pendingResult = nil
            idleActionsStack.isHidden = false
            previewActionsStack.isHidden = true
        }
    }

    private func showError(_ message: String) {
        pendingResult = nil
        idleActionsStack.isHidden = false
        previewActionsStack.isHidden = true
        outTextLabel.isHidden = true
        dividerView.isHidden = true
        backTextLabel.isHidden = true
        statusHintLabel.isHidden = false
        statusHintLabel.textColor = .systemRed
        statusHintLabel.text = "❌ \(message)"
    }

    private func performOutgoingTranslation(autoReplace: Bool) {
        guard hasFullAccess else {
            showError("请先在系统键盘设置里开启「允许完全访问」。")
            return
        }
        guard !config.apiKey.isEmpty else {
            showError(GeminiError.missingAPIKey.userMessage)
            return
        }

        guard let extracted = extractCurrentInput() else {
            showError(GeminiError.emptyInput.userMessage)
            return
        }
        currentExtraction = extracted

        let lang = config.targetLanguage
        setLoading(true, message: "Gemini（\(config.modelName)）正在润色并翻译为\(lang.chineseName)...")

        gemini.translateOutgoing(
            text: extracted.text,
            targetLanguage: lang,
            tone: config.tone,
            apiKey: config.apiKey,
            model: config.modelName
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setLoading(false)
                switch result {
                case .success(let translated):
                    if autoReplace {
                        self.applyReplacement(extraction: extracted, translatedText: translated.out)
                        self.showResultCard(
                            result: translated,
                            targetLang: lang,
                            backPrefix: "✅ 已替换上屏｜中文回译：",
                            allowReplace: false
                        )
                        if self.config.autoSwitchBackAfterReplace {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
                                self?.advanceToNextInputMode()
                            }
                        }
                    } else {
                        self.showResultCard(
                            result: translated,
                            targetLang: lang,
                            backPrefix: "中文回译核对：",
                            allowReplace: true
                        )
                    }
                case .failure(let error):
                    self.showError(error.userMessage)
                }
            }
        }
    }

    private func applyReplacement(extraction: InputExtraction, translatedText: String) {
        if !extraction.isSelection {
            for _ in 0..<extraction.deleteCountBeforeCursor {
                textDocumentProxy.deleteBackward()
            }
        }
        textDocumentProxy.insertText(translatedText)
    }

    // MARK: - Actions

    @objc private func handleSelectLanguage(_ sender: UIButton) {
        guard let code = sender.accessibilityIdentifier else { return }
        config.targetLanguage = LanguageOption.find(byCode: code)
        updateLanguageButtonStyles()
        if !isLoading && pendingResult == nil {
            refreshIdlePreviewFromInputBox()
        }
    }

    @objc private func handleTranslatePreview() {
        performOutgoingTranslation(autoReplace: false)
    }

    @objc private func handleExpressReplace() {
        performOutgoingTranslation(autoReplace: true)
    }

    @objc private func handleConfirmReplace() {
        guard let result = pendingResult else { return }
        let extraction = currentExtraction ?? extractCurrentInput()
        if let extraction = extraction {
            applyReplacement(extraction: extraction, translatedText: result.out)
        } else {
            textDocumentProxy.insertText(result.out)
        }
        pendingResult = nil
        idleActionsStack.isHidden = false
        previewActionsStack.isHidden = true
        statusHintLabel.isHidden = false
        statusHintLabel.textColor = .systemGreen
        statusHintLabel.text = "✅ 已将\(config.targetLanguage.chineseName)替换到输入框，现在可直接点发送！"

        if config.autoSwitchBackAfterReplace {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.advanceToNextInputMode()
            }
        }
    }

    @objc private func handleCancelPreview() {
        refreshIdlePreviewFromInputBox()
    }

    @objc private func handleTranslateClipboard() {
        guard hasFullAccess else {
            showError("请先开启「允许完全访问」以读取剪贴板并联网。")
            return
        }
        guard !config.apiKey.isEmpty else {
            showError(GeminiError.missingAPIKey.userMessage)
            return
        }
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !clip.isEmpty else {
            showError("剪贴板是空的，请先长按复制客户发来的外语消息。")
            return
        }

        setLoading(true, message: "Gemini 正在将剪贴板外语译成中文...")
        gemini.translateClipboardToChinese(
            text: clip,
            apiKey: config.apiKey,
            model: config.modelName
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setLoading(false)
                switch result {
                case .success(let res):
                    self.showResultCard(
                        result: res,
                        targetLang: nil,
                        backPrefix: "识别客户语种：",
                        allowReplace: false
                    )
                case .failure(let err):
                    self.showError(err.userMessage)
                }
            }
        }
    }

    @objc private func handleDeleteBackward() {
        textDocumentProxy.deleteBackward()
        if !isLoading && pendingResult == nil {
            refreshIdlePreviewFromInputBox()
        }
    }

    @objc private func handleSwitchKeyboard() {
        advanceToNextInputMode()
    }

    @objc private func handleOpenSettings() {
        if let existing = settingsOverlay {
            existing.refreshState()
            existing.isHidden = false
            return
        }
        let overlay = SettingsOverlayView(config: config, gemini: gemini)
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.onClose = { [weak self] in
            self?.settingsOverlay?.isHidden = true
            self?.refreshIdlePreviewFromInputBox()
        }
        overlay.onConfigChanged = { [weak self] in
            self?.updateLanguageButtonStyles()
        }
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        settingsOverlay = overlay
    }
}

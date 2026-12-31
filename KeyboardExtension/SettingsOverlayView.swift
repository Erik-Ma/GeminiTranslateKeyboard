import UIKit

final class SettingsOverlayView: UIView {
    var onClose: (() -> Void)?
    var onConfigChanged: (() -> Void)?

    private let config: KeyboardConfigStore
    private let gemini: GeminiService

    private let scrollView = UIScrollView()
    private let stack = UIStackView()

    private let keyStatusLabel = UILabel()
    private let currentModelLabel = UILabel()
    private let feedbackLabel = UILabel()
    private let modelScrollView = UIScrollView()
    private let modelPillStack = UIStackView()
    private var displayedModels: [String] = KeyboardConfigStore.availableModels

    private let toneControl = UISegmentedControl(items: TranslationTone.allCases.map { $0.displayName })
    private let autoSwitchControl = UISwitch()
    private let testButton = UIButton(type: .system)
    private let fetchModelsButton = UIButton(type: .system)

    init(config: KeyboardConfigStore, gemini: GeminiService) {
        self.config = config
        self.gemini = gemini
        super.init(frame: .zero)
        if !displayedModels.contains(config.modelName) {
            displayedModels.insert(config.modelName, at: 0)
        }
        setupUI()
        refreshState()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func refreshState() {
        let hasKey = !config.apiKey.isEmpty
        keyStatusLabel.text = hasKey
            ? "Gemini API Key：\(config.maskedAPIKey)"
            : "Gemini API Key：未配置（先复制 Key 再点下方导入）"
        keyStatusLabel.textColor = hasKey ? .systemGreen : .systemOrange

        currentModelLabel.text = "当前模型：\(config.modelName)"
        if !displayedModels.contains(config.modelName) {
            displayedModels.insert(config.modelName, at: 0)
        }
        rebuildModelPills()

        if let toneIndex = TranslationTone.allCases.firstIndex(of: config.tone) {
            toneControl.selectedSegmentIndex = toneIndex
        } else {
            toneControl.selectedSegmentIndex = 0
        }

        autoSwitchControl.isOn = config.autoSwitchBackAfterReplace
    }

    private func setupUI() {
        backgroundColor = .systemBackground

        let header = UIStackView()
        header.axis = .horizontal
        header.alignment = .center
        header.distribution = .equalSpacing
        header.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "⚙ Gemini 翻译键盘设置"
        titleLabel.font = .boldSystemFont(ofSize: 15)
        titleLabel.textColor = .label

        let doneButton = UIButton(type: .system)
        doneButton.setTitle("完成", for: .normal)
        doneButton.titleLabel?.font = .boldSystemFont(ofSize: 15)
        doneButton.addTarget(self, action: #selector(handleClose), for: .touchUpInside)

        header.addArrangedSubview(titleLabel)
        header.addArrangedSubview(doneButton)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true

        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(header)
        addSubview(scrollView)
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            header.heightAnchor.constraint(equalToConstant: 28),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -12)
        ])

        keyStatusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        keyStatusLabel.numberOfLines = 2
        stack.addArrangedSubview(keyStatusLabel)

        let keyButtonRow = UIStackView()
        keyButtonRow.axis = .horizontal
        keyButtonRow.spacing = 8
        keyButtonRow.distribution = .fillProportionally

        let importButton = makeActionButton(title: "📋 导入 Key", bg: .systemBlue, fg: .white)
        importButton.addTarget(self, action: #selector(handleImportKey), for: .touchUpInside)

        testButton.setTitle("🧪 测试连接", for: .normal)
        testButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        testButton.backgroundColor = .secondarySystemBackground
        testButton.setTitleColor(.label, for: .normal)
        testButton.layer.cornerRadius = 8
        testButton.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        testButton.addTarget(self, action: #selector(handleTestConnection), for: .touchUpInside)

        let clearButton = makeActionButton(title: "清除", bg: .systemRed.withAlphaComponent(0.14), fg: .systemRed)
        clearButton.addTarget(self, action: #selector(handleClearKey), for: .touchUpInside)

        keyButtonRow.addArrangedSubview(importButton)
        keyButtonRow.addArrangedSubview(testButton)
        keyButtonRow.addArrangedSubview(clearButton)
        stack.addArrangedSubview(keyButtonRow)

        feedbackLabel.font = .systemFont(ofSize: 12)
        feedbackLabel.textColor = .secondaryLabel
        feedbackLabel.numberOfLines = 0
        feedbackLabel.isHidden = true
        stack.addArrangedSubview(feedbackLabel)

        currentModelLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        currentModelLabel.textColor = .secondaryLabel
        stack.addArrangedSubview(currentModelLabel)

        modelScrollView.showsHorizontalScrollIndicator = false
        modelScrollView.alwaysBounceHorizontal = true
        modelScrollView.heightAnchor.constraint(equalToConstant: 32).isActive = true

        modelPillStack.axis = .horizontal
        modelPillStack.spacing = 6
        modelPillStack.translatesAutoresizingMaskIntoConstraints = false
        modelScrollView.addSubview(modelPillStack)

        NSLayoutConstraint.activate([
            modelPillStack.topAnchor.constraint(equalTo: modelScrollView.contentLayoutGuide.topAnchor),
            modelPillStack.bottomAnchor.constraint(equalTo: modelScrollView.contentLayoutGuide.bottomAnchor),
            modelPillStack.leadingAnchor.constraint(equalTo: modelScrollView.contentLayoutGuide.leadingAnchor),
            modelPillStack.trailingAnchor.constraint(equalTo: modelScrollView.contentLayoutGuide.trailingAnchor),
            modelPillStack.heightAnchor.constraint(equalTo: modelScrollView.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(modelScrollView)

        let modelToolsRow = UIStackView()
        modelToolsRow.axis = .horizontal
        modelToolsRow.spacing = 8
        modelToolsRow.distribution = .fillEqually

        fetchModelsButton.setTitle("🔍 拉取可用模型", for: .normal)
        fetchModelsButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        fetchModelsButton.backgroundColor = .systemBlue.withAlphaComponent(0.14)
        fetchModelsButton.setTitleColor(.systemBlue, for: .normal)
        fetchModelsButton.layer.cornerRadius = 8
        fetchModelsButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        fetchModelsButton.addTarget(self, action: #selector(handleFetchModels), for: .touchUpInside)

        let pasteModelButton = makeActionButton(title: "📋 粘贴自定义模型名", bg: .secondarySystemBackground, fg: .label)
        pasteModelButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        pasteModelButton.addTarget(self, action: #selector(handlePasteCustomModel), for: .touchUpInside)

        modelToolsRow.addArrangedSubview(fetchModelsButton)
        modelToolsRow.addArrangedSubview(pasteModelButton)
        stack.addArrangedSubview(modelToolsRow)

        stack.addArrangedSubview(makeSectionLabel("翻译语气风格"))
        toneControl.addTarget(self, action: #selector(handleToneChanged), for: .valueChanged)
        stack.addArrangedSubview(toneControl)

        let switchRow = UIStackView()
        switchRow.axis = .horizontal
        switchRow.alignment = .center
        switchRow.distribution = .equalSpacing

        let switchLabel = UILabel()
        switchLabel.text = "替换上屏后自动切回系统键盘"
        switchLabel.font = .systemFont(ofSize: 13)
        switchLabel.textColor = .label

        autoSwitchControl.addTarget(self, action: #selector(handleAutoSwitchChanged), for: .valueChanged)
        switchRow.addArrangedSubview(switchLabel)
        switchRow.addArrangedSubview(autoSwitchControl)
        stack.addArrangedSubview(switchRow)
    }

    private func rebuildModelPills() {
        for view in modelPillStack.arrangedSubviews {
            modelPillStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        let current = config.modelName
        for model in displayedModels {
            let btn = UIButton(type: .system)
            btn.setTitle(model, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            btn.layer.cornerRadius = 8
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
            let isSelected = (model == current)
            btn.backgroundColor = isSelected ? .systemBlue : .secondarySystemBackground
            btn.setTitleColor(isSelected ? .white : .label, for: .normal)
            btn.accessibilityIdentifier = model
            btn.addTarget(self, action: #selector(handleSelectModelPill(_:)), for: .touchUpInside)
            modelPillStack.addArrangedSubview(btn)
        }
    }

    private func makeSectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .secondaryLabel
        return label
    }

    private func makeActionButton(title: String, bg: UIColor, fg: UIColor) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        btn.backgroundColor = bg
        btn.setTitleColor(fg, for: .normal)
        btn.layer.cornerRadius = 8
        btn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
        return btn
    }

    private func showFeedback(_ text: String, isError: Bool = false) {
        feedbackLabel.text = text
        feedbackLabel.textColor = isError ? .systemRed : .systemGreen
        feedbackLabel.isHidden = false
    }

    @objc private func handleClose() {
        onClose?()
    }

    @objc private func handleImportKey() {
        guard let raw = UIPasteboard.general.string else {
            showFeedback("剪贴板为空，请先复制你的 Gemini API Key（确保已开启键盘「允许完全访问」）。", isError: true)
            return
        }
        guard let cleaned = KeyboardConfigStore.sanitizeImportedAPIKey(raw) else {
            showFeedback("剪贴板内容不像有效的 API Key（包含空格或长度不足），请重新复制 Key 后再点导入。", isError: true)
            return
        }
        config.apiKey = cleaned
        refreshState()
        onConfigChanged?()
        showFeedback("✅ 已保存至本机 Keychain（\(config.maskedAPIKey)）。建议先点「拉取可用模型」或「测试连接」。")
    }

    @objc private func handleClearKey() {
        config.apiKey = ""
        refreshState()
        onConfigChanged?()
        showFeedback("已清除本地保存的 API Key。", isError: false)
    }

    @objc private func handleSelectModelPill(_ sender: UIButton) {
        guard let model = sender.accessibilityIdentifier else { return }
        config.modelName = model
        refreshState()
        onConfigChanged?()
        showFeedback("已切换模型为：\(model)，可点「测试连接」验证。", isError: false)
    }

    @objc private func handleFetchModels() {
        guard !config.apiKey.isEmpty else {
            showFeedback("请先点「导入 Key」填入你的 Gemini API Key。", isError: true)
            return
        }
        fetchModelsButton.isEnabled = false
        showFeedback("正在向 Google 查询你当前 Key 可用的模型列表...", isError: false)

        gemini.fetchAvailableModels(apiKey: config.apiKey) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.fetchModelsButton.isEnabled = true
                switch result {
                case .success(let models):
                    self.displayedModels = models
                    if let first = models.first, !models.contains(self.config.modelName) {
                        self.config.modelName = first
                    }
                    self.refreshState()
                    self.onConfigChanged?()
                    self.showFeedback("✅ 拉取到 \(models.count) 个可用模型（已自动选：\(self.config.modelName)），左右滑动上方标签可切换！", isError: false)
                case .failure(let err):
                    self.showFeedback("❌ 拉取失败：\(err.userMessage)", isError: true)
                }
            }
        }
    }

    @objc private func handlePasteCustomModel() {
        guard let raw = UIPasteboard.general.string,
              let cleaned = KeyboardConfigStore.sanitizeModelName(raw) else {
            showFeedback("请先复制模型名（例如 gemini-3.8-flash），再点此按钮粘贴设置。", isError: true)
            return
        }
        config.modelName = cleaned
        if !displayedModels.contains(cleaned) {
            displayedModels.insert(cleaned, at: 0)
        }
        refreshState()
        onConfigChanged?()
        showFeedback("✅ 已设置为自定义模型：\(cleaned)，可点「测试连接」验证。", isError: false)
    }

    @objc private func handleTestConnection() {
        guard !config.apiKey.isEmpty else {
            showFeedback("请先从剪贴板导入你的 Gemini API Key。", isError: true)
            return
        }
        testButton.isEnabled = false
        showFeedback("正在直连 Google Gemini（\(config.modelName)）测试...", isError: false)

        gemini.testConnection(apiKey: config.apiKey, model: config.modelName) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.testButton.isEnabled = true
                switch result {
                case .success(let res):
                    self.showFeedback("✅ 连接成功！测试俄语译文：\(res.out)", isError: false)
                case .failure(let err):
                    self.showFeedback("❌ \(err.userMessage)", isError: true)
                }
            }
        }
    }

    @objc private func handleToneChanged() {
        let idx = toneControl.selectedSegmentIndex
        if idx >= 0 && idx < TranslationTone.allCases.count {
            config.tone = TranslationTone.allCases[idx]
            onConfigChanged?()
            showFeedback("已切换风格为：\(config.tone.displayName)", isError: false)
        }
    }

    @objc private func handleAutoSwitchChanged() {
        config.autoSwitchBackAfterReplace = autoSwitchControl.isOn
        onConfigChanged?()
    }
}

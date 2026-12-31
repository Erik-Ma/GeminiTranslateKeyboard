import SwiftUI
import UIKit

struct ContentView: View {
    @State private var testText: String = "朋友，请稍等一下，因为今天是周末，我的货代休息了，周一给你确认最新运费。"

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("1. 三步启用（零开发者费用版）")) {
                    stepRow(
                        num: "1",
                        title: "添加键盘并开启「允许完全访问」",
                        detail: "点下方按钮前往系统设置 → 键盘 → 开启「Gemini 翻译键盘」及「允许完全访问」（直连 Google Gemini 必需）。"
                    )
                    stepRow(
                        num: "2",
                        title: "复制你的 Gemini API Key",
                        detail: "从 Google AI Studio 复制免费 API Key（所有请求直接由本机发往 Google 官方，不经任何第三方服务器）。"
                    )
                    stepRow(
                        num: "3",
                        title: "在键盘内导入 Key 即可使用",
                        detail: "点击下方测试框弹出键盘 → 点地球 🌐 切到「Gemini 翻译键盘」→ 点右上角 ⚙ → 点「从剪贴板导入 Key」。"
                    )
                }

                Section(header: Text("2. 快捷入口")) {
                    Button(action: openSystemSettings) {
                        HStack {
                            Image(systemName: "gearshape.fill")
                                .foregroundColor(.blue)
                            Text("前往 iPhone 系统设置开启键盘")
                                .fontWeight(.semibold)
                        }
                    }
                }

                Section(
                    header: Text("3. 现场测试框（可直接在这里试用俄语/阿语/英语翻译）"),
                    footer: Text("提示：为兼容免费 Apple ID 自签（不依赖 App Groups 付费权限），API Key 安全保存在键盘独立 Keychain 中，直接在键盘右上角 ⚙ 导入即可。")
                ) {
                    TextEditor(text: $testText)
                        .frame(minHeight: 110)
                        .font(.body)
                }

                Section(header: Text("4. 在 WhatsApp Business 中怎么用")) {
                    Text("① 平时正常用苹果自带中文键盘在 WhatsApp 输入框打完中文；\n② 点左下角地球 🌐 切到「Gemini 翻译键盘」；\n③ 选择「俄语 / 阿语 / 英语」，点「翻译预览」看中文回译确认无误后点「替换上屏」，或直接点「一键译成俄语」秒替换并自动切回系统键盘发送。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Gemini 翻译键盘")
        }
        .navigationViewStyle(.stack)
    }

    private func stepRow(num: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(num)
                .font(.caption.bold())
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Color.blue)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

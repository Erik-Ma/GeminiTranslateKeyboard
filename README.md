# Gemini 翻译键盘（iOS 开源免费版）

一款专为 **iPhone + WhatsApp Business 外贸聊天** 打造的开源 iOS 自定义翻译键盘：

- **100% 源码可控、零隐私担忧**：API Key 安全保存在本机 Keychain，网络请求由你手机直连 Google 官方 `generativelanguage.googleapis.com`，不经任何第三方服务器。
- **\$0 开发者费用、无需安装 Xcode**：自带 GitHub Actions 工作流，推送到你的 GitHub 仓库即可免费云端编译出 `.ipa` 安装包（Mac / Windows 均可操作）。
- **专门适配免费 Apple ID 签名**：完全不依赖付费账号专属的 `App Groups` 权限，免费个人账号 100% 编译和侧载通过。
- **零重造轮子，极速发外语**：照常用你最顺手的苹果自带中文键盘在官方 WhatsApp Business 里打字 → 点地球 🌐 切到本键盘 → 一键用 **Gemini API** 润色翻译成**俄语 / 阿拉伯语 / 英语**等 13 种外贸语种 → 附带**中文回译核对**防翻错报价 → 一键替换上屏发送。

---

## 第一步：推送到 GitHub 自动云编译 `.ipa`（Mac / Windows 通用，无需 Xcode）

### 1. 在 GitHub 上新建一个仓库
1. 登录 [GitHub](https://github.com) → 点击右上角 **`+` → `New repository`**。
2. 仓库名填例如 `GeminiTranslateKeyboard`。
   - 选 **Public（公开）**：GitHub Actions 免费无限额度（本仓库不包含你的 API Key，代码公开也完全安全）。
   - 选 **Private（私有）**：GitHub 免费账号每月提供 2,000 分钟额度（macOS 构建机按 10 倍计算，每月约可免费编译 60+ 次，个人完全够用）。
3. 点击 **Create repository** 创建空仓库。

### 2. 把本文件夹推送到你的 GitHub 仓库
在 Mac（终端）或 Windows（Git Bash / PowerShell）进入本项目文件夹，执行：

```bash
cd GeminiTranslateKeyboard
git init
git add .
git commit -m "init: Gemini iOS translate keyboard"
git branch -M main
git remote add origin https://github.com/你的GitHub用户名/GeminiTranslateKeyboard.git
git push -u origin main
```

### 3. 下载云端编好的 `.ipa` 安装包
1. 打开你的 GitHub 仓库页面，点击顶部 **`Actions`** 标签页。
2. 你会看到 **`Build Unsigned iOS IPA`** 正在自动运行（约 2~4 分钟，期间会先跑核心单元测试，再生成 Xcode 工程并打出未签名 `.ipa`）。
3. 变成绿色 ✅ 后，点进这次运行记录，拉到最底部 **`Artifacts`** 区域。
4. 点击下载 **`GeminiTranslateKeyboard-unsigned-ipa`**，解压后得到 **`GeminiTranslateKeyboard-unsigned.ipa`**。

---

## 第二步：首次给 iPhone 装 `SideStore`（只需用这一次电脑）

不花 \$99/年苹果开发者费时，免费 Apple ID 签出的 App 有效期为 7 天。通过开源免费的 **`SideStore`** + iPhone 定时快捷指令，可以做到**手机连 Wi-Fi 自动续签，之后彻底不再需要电脑**。

- 官方最新图文文档：[docs.sidestore.io](https://docs.sidestore.io)

### 电脑准备（二选一，Mac 更省事）
- **用 Mac（推荐）**：只需下载免费小软件 **AltServer for macOS**（约几十 MB，**不需要装 Xcode**）。
- **用 Windows**：需安装苹果官网非微软商店版的 **iTunes**、**iCloud**，以及 **AltServer for Windows**。

### 首次安装概要
1. 按 [docs.sidestore.io](https://docs.sidestore.io) 步骤，用数据线连接 iPhone 和电脑，通过 AltServer 将 `SideStore.ipa` 装进 iPhone，并生成一次配对文件导入 SideStore。
2. 在 iPhone 的 App Store 免费下载本地回环工具（如 **`StosVPN`** 或 SideStore 官方当前推荐的 `LocalDevVPN`）。
3. 在 iPhone **`设置 → 隐私与安全性 → 开发者模式`** 开启开发者模式（按提示重启一次手机）。

---

## 第三步：用 SideStore 安装你的翻译键盘

1. 把第一步下载解压出来的 **`GeminiTranslateKeyboard-unsigned.ipa`** 传到 iPhone（Mac 直接 AirDrop，Windows 可通过 iCloud 云盘或微信文件传输助手存到手机「文件」）。
2. 在 iPhone 打开 **`StosVPN`**（连上本地回环 VPN，确保手机连着 Wi-Fi）。
3. 打开 **SideStore** → 切到 **`My Apps`** → 点左上角 **`+`** → 选中 **`GeminiTranslateKeyboard-unsigned.ipa`**。
4. 提示处理 App Extensions 时，选择 **保留扩展（Keep App Extensions）**（非常重要，否则会删掉键盘扩展！）。
5. 等待几十秒安装完成，桌面会出现 **`Gemini 翻译键盘`** 图标。
6. 若首次打开提示「未受信任的开发者」，前往 iPhone **`设置 → 通用 → VPN 与设备管理`**，点你的 Apple ID 选择「信任」。

> **免费 Apple ID 限额说明**：最多同时保留 3 个自签 App（SideStore 占 1 个 + 本键盘占 1 个，共 2 个，刚好足够）。

---

## 第四步：配置每 3 天全自动续签（彻底告别手动管签名）

1. 打开 iPhone 自带的 **`快捷指令`** App → 底部切到 **`自动化`** → 点右上角 **`+`**。
2. 触发条件选 **`特定时间`**（例如每天或每周两次，如每周一、周四晚上 22:00）→ 勾选 **「立即运行」**（关闭「运行前询问」）。
3. 新建空白自动化，按顺序添加以下 5 个动作：
   1. **连接 VPN**：选择 `StosVPN`（或 `LocalDevVPN`）
   2. **等待**：`3 秒`
   3. **SideStore → `Refresh All Apps`（刷新所有 App）**
   4. **等待**：`3 秒`
   5. **断开 VPN**：选择 `StosVPN`
4. 点「完成」。以后只要手机在那个时间连着 Wi-Fi，就会自己把 7 天倒计时重新续满，你平时基本感知不到签名存在。

---

## 第五步：启用键盘 & 导入你的 Gemini API Key（30 秒搞定）

1. **添加并授权键盘**：
   - 打开 iPhone **`设置 → 通用 → 键盘 → 键盘 → 添加新键盘`** → 选择 **`Gemini 翻译键盘`**。
   - 回到键盘列表，点一下刚加进去的 **`Gemini 翻译键盘`** → 打开 **「允许完全访问」**（直连 Google Gemini API 必须开启网络权限）。
2. **获取免费 Gemini API Key**：
   - 前往 [Google AI Studio](https://aistudio.google.com/apikey) 创建一个免费 API Key（建议用**不绑信用卡的免费额度 Key**，零扣费风险），复制到 iPhone 剪贴板。
3. **导入 Key 并测试**：
   - 打开桌面上的 **`Gemini 翻译键盘`** App，点一下里面的**「现场测试框」**弹出输入法。
   - 点左下角地球 🌐 切换到 **`Gemini 翻译键盘`**。
   - 点键盘右上角 **`⚙`** → 点 **`📋 从剪贴板导入 Key`**（Key 会安全写入本机 Keychain，不会上传任何第三方）。
   - 点 **`🧪 测试连接`**，看到 **`✅ 连接成功！测试俄语译文：...`** 就全部配置完毕！

---

## 第六步：在官方 WhatsApp Business 里的日常用法

### 1. 发外语消息（俄语 / 阿拉伯语 / 英语等 13 种语种）
- **稳妥模式（推荐谈报价/货期时用）**：
  1. 在官方 WhatsApp Business 输入框里，照常用苹果自带中文键盘打完中文。
  2. 点左下角地球 🌐 切到 **`Gemini 翻译键盘`**（顶部默认选中你上次用的语种，如 **`俄语`**，可左右滑动切换阿语/英语/西语等）。
  3. 点 **`✨ 译成俄语预览`** → 卡片上方显示地道俄语，下方显示**中文回译核对**。
  4. 确认价格、日期、语气无误后，点 **`✅ 替换上屏`** → 自动把输入框里的中文换成俄语并切回系统键盘，直接点 WhatsApp 发送即可！
- **极速模式（熟客快聊）**：
  - 打完中文切过来直接点 **`⚡ 一键译成俄语`**，翻译完直接替换进输入框并自动切回系统键盘。

### 2. 顺手功能：剪贴板外语秒译中文
- 如果偶尔复制了客户发来的一句外语，切到键盘点左下角 **`📋 译剪贴板(外→中)`**，直接在键盘预览卡里显示中文意思。

---

## 常见问题排查（FAQ）

| 现象 | 原因与解决办法 |
| :--- | :--- |
| 提示「请先开启允许完全访问」 | 去 iPhone `设置 → 通用 → 键盘 → 键盘 → Gemini 翻译键盘` 打开「允许完全访问」。 |
| 提示「网络请求失败」 | 检查手机代理工具（如小火箭/Surge/Clash 等）是否已开启并可正常访问 `generativelanguage.googleapis.com`。 |
| 提示 `HTTP 404` 模型不可用 | 点键盘右上角 `⚙`，把模型在 `2.5 Flash` / `2.5 Lite` / `2.0 Flash` 之间切换一下再点「测试连接」。 |
| 提示 `HTTP 429` 频率限制 | Google 免费层触发短时限流，等 5~10 秒再点即可。 |
| 装完后在系统键盘列表里找不到它 | 在 SideStore 安装 `.ipa` 时务必选 **Keep App Extensions（保留扩展）**；若不小心选了移除，重新在 SideStore 覆盖安装一次即可。 |
| 为什么设置要在键盘右上角 `⚙` 里填，而不是在主 App 里填？ | 苹果禁止免费 Apple ID 开启 `App Groups` 共享容器权限。把设置和 Keychain 直接内置在键盘扩展里，就能 100% 兼容免费个人账号零报错运行。 |

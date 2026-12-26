import Foundation

/// UI text in Chinese when the system's first language is Chinese, English otherwise.
enum L {
    /// Follows the setting; "system" uses the Mac's first preferred language.
    static var isChinese: Bool {
        switch Preferences.uiLanguage {
        case "zh": true
        case "en": false
        default: Locale.preferredLanguages.first?.hasPrefix("zh") ?? false
        }
    }

    static func t(_ zh: String, _ en: String) -> String { isChinese ? zh : en }

    // Menu
    static func translateTo(_ language: TranslateLanguage) -> String {
        t("AI 翻译为\(language.displayName)", "Translate to \(language.displayName)")
    }
    static var translateShort: String { t("AI 翻译为", "Translate to") }
    static var translateMenu: String { t("AI 翻译语言", "Translation Language") }
    static var settings: String { t("设置…", "Settings…") }
    static var quit: String { t("退出 ZnKeyboard", "Quit ZnKeyboard") }

    // Review panel
    static var working: String { t("处理中…", "Working…") }
    static var replace: String { t("替换", "Replace") }
    static var copy: String { t("复制", "Copy") }
    static var cancel: String { t("取消", "Cancel") }
    static var openSettings: String { t("打开设置", "Open Settings") }
    static var screenshotTranslate: String { t("截图翻译", "Screenshot Translate") }
    static var screenshotTranslateTo: String { t("截图翻译为", "Screenshot to") }
    static var screenshotTarget: String { t("划词和截图翻译为", "Selection and screenshots to") }
    static var screenshotTargetNote: String {
        t("原文是中文时翻成英文；图片只在本机识别，不会上传。", "Chinese text goes to English. Images are read on this Mac and never uploaded.")
    }
    static var translateTarget: String { t("AI 翻译为", "Translate to") }
    static var translateStyle: String { t("翻译风格", "Style") }
    static var translateStyleNote: String { t("只影响「AI 翻译」的语气。阅读和截图翻译始终忠于原文。", "How Translate in text boxes sounds. Reading and screenshot translations always stay faithful to the original.") }
    static var translateTargetNote: String { t("用于输入框里的「AI 翻译」。", "For Translate in text boxes.") }
    static var originalText: String { t("原文", "Original") }
    /// The selection toolbar's button, with the language in its own menu beside it.
    static var translateButton: String { t("AI 翻译", "Translate") }
    static var readButton: String { t("翻译", "Translate") }
    static var copied: String { t("已复制", "Copied") }
    static var copyOriginal: String { t("复制原文", "Copy Original") }
    static var copyTranslation: String { t("复制译文", "Copy Translation") }
    static var noTextFound: String { t("截图里没有识别到文字。", "No text found in the screenshot.") }
    static var ocrFailed: String { t("识别文字失败，请再试一次。", "Couldn't read the text. Try again.") }
    static var screenRecording: String { t("屏幕录制", "Screen Recording") }
    static var screenRecordingNote: String { t("只在截图翻译时使用，截图在本机识别。开启后需要重新打开 ZnKeyboard。", "Only for screenshot translate; the screenshot is read on this Mac. Reopen ZnKeyboard after turning it on.") }
    static var relaunch: String { t("重新打开 ZnKeyboard", "Reopen ZnKeyboard") }
    static var needScreenRecording: String {
        t("截图翻译需要「屏幕录制」权限。点「去授权」打开 ZnKeyboard 的开关，然后在设置的「权限」页点「重新打开 ZnKeyboard」。",
          "Screenshot translation needs Screen Recording access. Click Grant Access, turn on ZnKeyboard, then click Reopen ZnKeyboard on the Permissions page in Settings.")
    }
    static var retry: String { t("重试", "Try Again") }
    static var regenerate: String { t("重新生成", "Regenerate") }
    static var closeHint: String { t("关闭（esc）", "Close (esc)") }
    static var copyHint: String { t("复制结果（⌘C）", "Copy the result (⌘C)") }
    static var about: String { t("关于 ZnKeyboard", "About ZnKeyboard") }
    static var checkForUpdates: String { t("检查更新…", "Check for Updates…") }
    static func updateAvailable(_ version: String) -> String { t("有新版本 \(version)", "ZnKeyboard \(version) is available") }
    static func updateAvailableNote(_ current: String) -> String {
        t("你正在使用 \(current)。点「立即更新」会自动下载并替换，完成后重新打开 ZnKeyboard，设置、API Key 和权限都会保留。",
          "You have \(current). Update Now downloads and installs it, then reopens ZnKeyboard; your settings, API key and permissions stay.")
    }
    static var updateNow: String { t("立即更新", "Update Now") }
    static func newVersionMenu(_ version: String) -> String { t("有新版本 \(version)，立即更新…", "Update to \(version)…") }
    static func downloadingUpdate(_ version: String) -> String { t("正在下载 ZnKeyboard \(version)…", "Downloading ZnKeyboard \(version)…") }
    static var installingUpdate: String { t("正在安装，完成后会自动重新打开…", "Installing; ZnKeyboard will reopen…") }
    static var updateFailed: String { t("更新没有完成", "The update didn't finish") }
    static func updateFailedNote(_ reason: String) -> String {
        t("\(reason)\n当前版本没有改动。可以到下载页手动安装新版本。", "\(reason)\nNothing was changed. You can install the new version from the download page.")
    }
    static var downloadFailed: String { t("下载失败，请检查网络。", "The download failed. Check your connection.") }
    static var updateDamaged: String { t("下载的安装包不完整。", "The downloaded package is incomplete.") }
    static var updateNotTrusted: String { t("新版本的签名校验没有通过，为安全起见没有安装。", "The new version's signature didn't check out, so it wasn't installed.") }
    static var updateNoPermission: String { t("没有权限替换「应用程序」里的 ZnKeyboard。", "ZnKeyboard in Applications couldn't be replaced (no permission).") }
    static var openAtLogin: String { t("开机自动启动", "Open at login") }
    static var openAtLoginNote: String { t("登录 Mac 后在菜单栏待命", "Wait in the menu bar after you log in") }
    static var openAtLoginApproval: String { t("还需要在系统设置的「登录项」里允许 ZnKeyboard", "Allow ZnKeyboard under Login Items in System Settings too") }
    static var openLoginItems: String { t("打开登录项设置", "Open Login Items") }
    static var automaticUpdates: String { t("自动检查更新", "Check for updates automatically") }
    static var automaticUpdatesNote: String { t("每天检查一次，有新版本时提醒你，点一下即可更新。", "Checks once a day and offers new versions; one click installs them.") }
    static var anonymousStats: String { t("发送匿名使用统计", "Send anonymous usage statistics") }
    static var anonymousStatsNote: String {
        t("每天一次，只发送随机编号、平台、版本和使用次数，不包含任何文字。", "Once a day: a random ID, platform, version and how often you used it. Never any text.")
    }
    static var download: String { t("下载", "Download") }
    static var later: String { t("以后再说", "Later") }
    static func upToDate(_ current: String) -> String { t("ZnKeyboard \(current) 已是最新版本", "ZnKeyboard \(current) is up to date") }
    static var updateCheckFailed: String { t("无法检查更新", "Couldn't check for updates") }
    static var updateCheckFailedNote: String { t("请检查网络，或到 GitHub 发布页查看最新版本。", "Check your connection, or see the latest release on GitHub.") }
    static var openReleases: String { t("打开发布页", "Open Releases") }
    static var ok: String { t("好", "OK") }

    // Errors
    static var needKey: String { t("请先在设置里填写 API Key。", "Add your API key in Settings first.") }
    static var needModel: String { t("请先在设置里填写模型。", "Enter a model in Settings first.") }
    static var badEndpoint: String {
        t("API 地址无效，请在设置里填写以 https:// 开头的地址。", "The API address is invalid. Enter one starting with https:// in Settings.")
    }
    static var noSelection: String { t("请先选中要处理的文字。", "Select some text first.") }
    static var tooLong: String { t("文字太长，请分段处理（最多 5000 字）。", "The text is too long; do it in parts (5,000 characters max).") }
    static var noChange: String { t("没有需要修改的地方。", "Nothing to change.") }
    static var keyRejected: String { t("API Key 无效或没有权限，请在设置里检查 Key。", "The API key was refused. Check it in Settings.") }
    /// 400/404/422: usually a model the server doesn't have, or an address that isn't its API.
    static func badRequest(_ code: Int, _ reason: String) -> String {
        let reason = reason.isEmpty ? "" : "\n\(reason)"
        return t("服务商不接受这个请求（\(code)），请在设置里检查模型和 API 地址。\(reason)",
                 "The provider didn't accept the request (\(code)). Check the model and API address in Settings.\(reason)")
    }
    static var badResponse: String { t("AI 没有返回可用的结果，请再试一次。", "The AI returned nothing usable. Try again.") }
    static func providerBusy(_ code: Int) -> String {
        t("AI 服务商暂时繁忙（\(code)），自动重试后仍未成功。请稍后再试，或在设置里换用其他服务商。",
          "The AI provider is busy right now (\(code)) and still didn't answer after a few tries. Try again shortly, or switch providers in Settings.")
    }
    static var rateLimited: String {
        t("请求太频繁，或免费额度已用完（429）。请稍后再试，或检查账户额度。", "Too many requests, or the free quota is used up (429). Try again later, or check your account.")
    }
    static var outOfCredit: String {
        t("AI 账户余额不足（402），请充值后再试。", "Your AI account is out of credit (402). Top it up and try again.")
    }
    static func requestFailed(_ code: Int, _ body: String) -> String {
        t("AI 请求失败（\(code)）。", "The AI request failed (\(code)).")
    }
    static var timedOut: String { t("AI 服务没有及时回应，请稍后重试。", "The AI service took too long to answer. Try again in a moment.") }
    static var networkFailed: String { t("无法连接 AI 服务，请检查网络和 API 地址。", "Couldn't reach the AI service. Check your connection and API address.") }
    static var needAccessibility: String {
        t("需要「辅助功能」权限才能读取和替换选中的文字。点「去授权」，在列表里打开 ZnKeyboard 的开关即可。", "ZnKeyboard needs Accessibility access to read and replace selected text. Click Grant Access and turn on ZnKeyboard.")
    }

    // Settings
    static var settingsTitle: String { t("ZnKeyboard 设置", "ZnKeyboard Settings") }

    static var aiSection: String { t("AI 服务", "AI service") }
    static var provider: String { t("服务商", "Provider") }
    static var openAICompatible: String { t("OpenAI 兼容", "OpenAI compatible") }
    static var apiBaseURL: String { t("API 地址", "API address") }
    static var apiKey: String { t("API Key", "API key") }
    static var apiKeyPlaceholder: String { t("输入 API Key", "Enter your API key") }
    static var modelIDPlaceholder: String { t("输入模型 ID", "Enter a model ID") }
    static var chooseModel: String { t("选择模型", "Choose a model") }
    static var deepSeekNote: String {
        t("地址已内置，填好 API Key 就能用，国内可直连。翻译时，选中的文字会发给 DeepSeek。",
          "The address is built in, so a key is all you need; fast in mainland China. When you translate, the selected text is sent to DeepSeek.")
    }
    static var openAINote: String {
        t("可接 OpenAI、OpenRouter 等兼容服务，填写对方的 API 地址和模型。翻译时，选中的文字会发给该服务。",
          "Works with OpenAI, OpenRouter and other compatible services: enter their API address and model. When you translate, the selected text is sent to that service.")
    }
    static var keyChecking: String { t("正在验证 API Key…", "Checking the API key…") }
    static var keyWorks: String { t("API Key 可用", "API key works") }
    static var keyInvalid: String { t("API Key 无效或没有权限，请检查是否复制完整、是否已过期。", "This API key was rejected. Check it was copied in full and is still active.") }
    static func keyUnverified(_ reason: String) -> String { t("暂时无法验证 API Key：\(reason)", "Couldn't check the API key: \(reason)") }
    static var regionUnsupported: String {
        t("Gemini 在你所在的地区不可用，请改用 DeepSeek，或通过代理网络使用。", "Gemini isn't available in your region. Use DeepSeek, or reach Gemini through a proxy.")
    }
    static var getDeepSeekKey: String { t("在 DeepSeek 开放平台获取", "Get one on the DeepSeek platform") }
    static var noKeyYet: String { t("还没有 Key？", "No key yet?") }
    static var getKey: String { t("在 Google AI Studio 免费获取", "Get one free in Google AI Studio") }
    static var model: String { t("模型", "Model") }
    static var recommended: String { t("推荐", "recommended") }
    static var modelNote: String {
        t("Flash-Lite 速度快、费用低，适合日常翻译；Helium 更强，费用也更高。翻译时，选中的文字会发给 Google Gemini。",
          "Flash-Lite is fast and low-cost, enough for everyday translation; Helium is stronger and costs more. When you translate, the selected text is sent to Google Gemini.")
    }

    static var usageSection: String { t("使用", "Usage") }
    static var languagesGroup: String { t("翻译语言", "Languages") }
    static var buttonsGroup: String { t("选中文字时显示按钮", "Show buttons on selected text") }
    static var caretToolbar: String { t("输入框", "In text boxes") }
    static var caretToolbarNote: String { t("AI 翻译", "Translate") }
    static var readingToolbar: String { t("网页和文档", "On web pages and documents") }
    static var readingToolbarNote: String { t("划词翻译", "Translate what you read") }
    static var readShort: String { t("翻译为", "Translate to") }
    static var pinCard: String { t("固定，点别处时不关闭", "Pin to keep it open") }
    static var unpinCard: String { t("取消固定", "Unpin") }
    static var shortcutsSection: String { t("快捷键", "Shortcuts") }
    static var translateShortcut: String { t("AI 翻译", "Translate") }
    static var screenshotShortcut: String { t("截图翻译", "Screenshot translate") }
    static var shortcutsNote: String {
        t("选中文字后按「AI 翻译」：输入框里的文字直接翻译替换，网页和文档里的文字弹出译文，没有按钮的 App 里也行。截图翻译按下后框选要翻译的区域。点一下快捷键即可修改。",
          "Select text and press Translate: text in a text box is translated in place, text on a web page or in a document gets a translation to read, even where no buttons appear. For screenshot translate, drag over the area to translate. Click a shortcut to change it.")
    }
    static var pressShortcut: String { t("按下新快捷键…", "Press keys…") }
    static var shortcutHint: String { t("点击后按下新的组合键，Esc 取消", "Click, then press the new combination; Esc cancels") }
    static var resetDefault: String { t("恢复默认", "Reset") }
    static var needModifier: String { t("需要包含 ⌘、⌥ 或 ⌃ 中的至少一个。", "Include at least one of ⌘, ⌥ or ⌃.") }
    static var shortcutUsedByOther: String { t("另一个功能已在用这个快捷键。", "The other action already uses this shortcut.") }
    static var shortcutTaken: String { t("这个快捷键已被其他 App 占用，换一个试试。", "Another app already uses this shortcut. Try another.") }

    static var permission: String { t("权限", "Permissions") }
    static var accessibility: String { t("辅助功能", "Accessibility") }
    static var granted: String { t("已开启", "On") }
    static var notGranted: String { t("未开启", "Off") }
    static var grant: String { t("去授权", "Grant Access…") }
    static var accessibilityNote: String {
        t("用来读取和替换你选中的文字，翻译需要。", "Reads and replaces the text you select; Translate needs it.")
    }
    static var needAccessibilityMenu: String { t("需要开启辅助功能权限…", "Accessibility Access Needed…") }

    static var generalSection: String { t("通用", "General") }
    static var uiLanguage: String { t("界面语言", "Language") }
    static var followSystem: String { t("跟随系统", "System") }
    static var version: String { t("版本", "Version") }
}

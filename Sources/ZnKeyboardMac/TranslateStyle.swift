/// How a translation to send should sound, with the same instructions as on iOS. Translations to read
/// are always faithful.
enum TranslateStyle: String, CaseIterable, Sendable {
    /// As the text itself sounds: nothing is added to the prompt.
    case auto, casual, business, polite, concise

    /// Following the UI language.
    var displayName: String {
        switch self {
        case .auto: L.t("自动", "Automatic")
        case .casual: L.t("日常", "Casual")
        case .business: L.t("商务", "Business")
        case .polite: L.t("礼貌", "Polite")
        case .concise: L.t("简洁", "Concise")
        }
    }

    private var instruction: String? {
        switch self {
        case .auto: return nil
        case .casual: return "Casual. Write the way a native speaker texts a friend or family member: relaxed, warm, everyday words, contractions where the language has them. No business phrases or stiff courtesy, and no slang the user's text does not suggest."
        case .business: return "Business. Write the way an experienced professional writes to a client or partner: clear, courteous, correct terms, complete sentences. Not stiff, wordy, or old-fashioned."
        case .polite: return "Polite. Be considerate and tactful, softening requests, refusals, and apologies the way a courteous native speaker would, with the language's polite forms where it has them. Not servile or long-winded."
        case .concise: return "Concise. Say it in as few words as sound natural: short, direct sentences, without filler or pleasantries. Keep every fact, number, question, and request."
        }
    }

    /// What follows the translate prompt, which otherwise keeps the text's own tone.
    var prompt: String {
        guard let instruction else { return "" }
        return """


        ---

        Style chosen by the user: \(instruction)

        This overrides any earlier instruction to keep the tone or level of formality, or to change as little as possible. It changes only how the text sounds: keep the meaning and intent, and do not add facts, promises, greetings, or sign-offs that are not in the user's text.
        """
    }
}

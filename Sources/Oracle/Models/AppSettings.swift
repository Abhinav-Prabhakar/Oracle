import Foundation

enum STTMode: String, Codable, CaseIterable, Identifiable {
    case api
    case macOSDefault

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .api: return "API Provider"
        case .macOSDefault: return "macOS Default"
        }
    }
}

enum OrbTheme: String, Codable, CaseIterable, Identifiable {
    case ember
    case teal
    case slate

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ember: return "Ember"
        case .teal: return "Teal"
        case .slate: return "Slate"
        }
    }
}

@Observable
@MainActor
final class AppSettings {
    var providers: [Provider] = []
    var models: [AIModel] = []
    var selectedModelId: UUID?
    var sttMode: STTMode = .macOSDefault
    var sttProviderId: UUID?
    var sttModel: String = "gpt-4o-transcribe"
    
    // Dedicated self-hosted openai-edge-tts settings
    var ttsBaseURL: String = "http://localhost:5050/v1"
    var ttsVoice: String = "en-US-AvaNeural"
    var speechSpeed: Float = 1.0
    var inactivityTimeout: Double = 30.0

    var speakResponses: Bool = true
    var autoListenAfterSpeaking: Bool = true
    var customSystemPrompt: String = ""
    var temperature: Double = 0.7
    var orbTheme: OrbTheme = .ember

    let ttsApiKeyIdentifier = "oracle.tts.apiKey"
    private let providersKey = "oracle.providers"
    private let modelsKey = "oracle.models"
    private let modelIdKey = "oracle.selectedModelId"
    private let sttModeKey = "oracle.sttMode"
    private let sttProviderKey = "oracle.sttProviderId"
    private let sttModelKey = "oracle.sttModel"
    private let ttsBaseURLKey = "oracle.ttsBaseURL"
    private let ttsVoiceKey = "oracle.ttsVoice"
    private let speedKey = "oracle.speechSpeed"
    private let timeoutKey = "oracle.inactivityTimeout"
    private let speakResponsesKey = "oracle.speakResponses"
    private let autoListenAfterSpeakingKey = "oracle.autoListenAfterSpeaking"
    private let customSystemPromptKey = "oracle.customSystemPrompt"
    private let temperatureKey = "oracle.temperature"
    private let orbThemeKey = "oracle.orbTheme"

    init() {
        load()
        if providers.isEmpty {
            let openai = Provider.default
            providers = [openai]
            models = [
                AIModel(providerId: openai.id, modelId: "gpt-4o", displayName: "GPT-4o", isDefault: true)
            ]
            selectedModelId = models.first?.id
            sttProviderId = openai.id
        }
    }

    func load() {
        if let data = UserDefaults.standard.data(forKey: providersKey),
           let decoded = try? JSONDecoder().decode([Provider].self, from: data) {
            providers = decoded
        }
        if let data = UserDefaults.standard.data(forKey: modelsKey),
           let decoded = try? JSONDecoder().decode([AIModel].self, from: data) {
            models = decoded
        }
        if let idString = UserDefaults.standard.string(forKey: modelIdKey),
           let id = UUID(uuidString: idString) {
            selectedModelId = id
        }
        if let rawMode = UserDefaults.standard.string(forKey: sttModeKey),
           let mode = STTMode(rawValue: rawMode) {
            sttMode = mode
        }
        if let idString = UserDefaults.standard.string(forKey: sttProviderKey),
           let id = UUID(uuidString: idString) {
            sttProviderId = id
        }
        sttModel = UserDefaults.standard.string(forKey: sttModelKey) ?? "gpt-4o-transcribe"
        
        ttsBaseURL = UserDefaults.standard.string(forKey: ttsBaseURLKey) ?? "http://localhost:5050/v1"
        ttsVoice = UserDefaults.standard.string(forKey: ttsVoiceKey) ?? "en-US-AvaNeural"
        speechSpeed = UserDefaults.standard.object(forKey: speedKey) as? Float ?? 1.0
        inactivityTimeout = UserDefaults.standard.double(forKey: timeoutKey)
        if inactivityTimeout == 0 { inactivityTimeout = 30.0 }

        speakResponses = UserDefaults.standard.object(forKey: speakResponsesKey) != nil
            ? UserDefaults.standard.bool(forKey: speakResponsesKey) : true
        autoListenAfterSpeaking = UserDefaults.standard.object(forKey: autoListenAfterSpeakingKey) != nil
            ? UserDefaults.standard.bool(forKey: autoListenAfterSpeakingKey) : true
        customSystemPrompt = UserDefaults.standard.string(forKey: customSystemPromptKey) ?? ""
        temperature = UserDefaults.standard.object(forKey: temperatureKey) != nil
            ? UserDefaults.standard.double(forKey: temperatureKey) : 0.7
        if let rawTheme = UserDefaults.standard.string(forKey: orbThemeKey),
           let theme = OrbTheme(rawValue: rawTheme) {
            orbTheme = theme
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(providers) {
            UserDefaults.standard.set(data, forKey: providersKey)
        }
        if let data = try? JSONEncoder().encode(models) {
            UserDefaults.standard.set(data, forKey: modelsKey)
        }
        UserDefaults.standard.set(selectedModelId?.uuidString, forKey: modelIdKey)
        UserDefaults.standard.set(sttMode.rawValue, forKey: sttModeKey)
        UserDefaults.standard.set(sttProviderId?.uuidString, forKey: sttProviderKey)
        UserDefaults.standard.set(sttModel, forKey: sttModelKey)
        
        UserDefaults.standard.set(ttsBaseURL, forKey: ttsBaseURLKey)
        UserDefaults.standard.set(ttsVoice, forKey: ttsVoiceKey)
        UserDefaults.standard.set(speechSpeed, forKey: speedKey)
        UserDefaults.standard.set(inactivityTimeout, forKey: timeoutKey)

        UserDefaults.standard.set(speakResponses, forKey: speakResponsesKey)
        UserDefaults.standard.set(autoListenAfterSpeaking, forKey: autoListenAfterSpeakingKey)
        UserDefaults.standard.set(customSystemPrompt, forKey: customSystemPromptKey)
        UserDefaults.standard.set(temperature, forKey: temperatureKey)
        UserDefaults.standard.set(orbTheme.rawValue, forKey: orbThemeKey)
    }

    var selectedModel: AIModel? {
        models.first { $0.id == selectedModelId }
    }

    var selectedProvider: Provider? {
        guard let model = selectedModel else { return nil }
        return providers.first { $0.id == model.providerId }
    }

    var sttProvider: Provider? {
        providers.first { $0.id == sttProviderId }
    }
}

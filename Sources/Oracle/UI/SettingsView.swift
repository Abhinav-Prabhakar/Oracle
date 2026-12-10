import SwiftUI
import AppKit
import KeyboardShortcuts

// MARK: - Sections

private enum SettingsSection: String, CaseIterable, Identifiable {
    case setup
    case voice
    case intelligence
    case listening
    case behaviour
    case shortcuts
    case about

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .setup: return "Setup"
        case .voice: return "Voice"
        case .intelligence: return "Intelligence"
        case .listening: return "Listening"
        case .behaviour: return "Behaviour"
        case .shortcuts: return "Shortcuts"
        case .about: return "About"
        }
    }

    var systemImage: String {
        switch self {
        case .setup: return "checkmark.circle"
        case .voice: return "waveform"
        case .intelligence: return "cpu.fill"
        case .listening: return "ear.fill"
        case .behaviour: return "flame.fill"
        case .shortcuts: return "keyboard"
        case .about: return "info.circle"
        }
    }
}

struct ProviderTestMessage {
    var text: String
    var isError: Bool
}

private struct ProviderPreset: Identifiable {
    let name: String
    let baseURL: String
    var id: String { name }
}

// MARK: - Visual helpers

/// Brand detection for provider tiles: letters + a muted colour (brand hue desaturated
/// ~30% toward gray). Colour lives only inside these tiles. No drawn logos.
enum ProviderBrand {
    static func detect(name: String, baseURL: String) -> (letters: String, color: Color) {
        let haystack = "\(name) \(baseURL)".lowercased()
        if haystack.contains("openrouter") {
            return ("OR", Color(red: 0.40, green: 0.43, blue: 0.66))
        }
        if haystack.contains("deepseek") {
            return ("DS", Color(red: 0.36, green: 0.44, blue: 0.72))
        }
        if haystack.contains("lm studio") || haystack.contains("lmstudio") || haystack.contains("1234") {
            return ("LM", Color(red: 0.31, green: 0.49, blue: 0.48))
        }
        if haystack.contains("ollama") || haystack.contains("11434") {
            return ("Ol", Color(red: 0.32, green: 0.32, blue: 0.34))
        }
        if haystack.contains("together") {
            return ("T", Color(red: 0.36, green: 0.48, blue: 0.60))
        }
        if haystack.contains("groq") {
            return ("G", Color(red: 0.82, green: 0.37, blue: 0.30))
        }
        if haystack.contains("openai") {
            return ("O", Color(red: 0.16, green: 0.57, blue: 0.47))
        }
        let words = name.split(separator: " ").map(String.init)
        let letters: String
        if words.count > 1 {
            letters = "\(words[0].first ?? "?")\(words[1].first ?? "?")".uppercased()
        } else {
            letters = String(words.first?.first ?? "?").uppercased()
        }
        return (letters, Color(red: 0.43, green: 0.43, blue: 0.45))
    }
}

/// Squircle tile with provider letters. Accent ring marks the currently selected provider.
struct ProviderMonogram: View {
    let name: String
    let baseURL: String
    var size: CGFloat = 34
    var isSelected: Bool = false

    var body: some View {
        let brand = ProviderBrand.detect(name: name, baseURL: baseURL)
        Text(brand.letters)
            .font(.system(size: size * (brand.letters.count > 1 ? 0.34 : 0.42), weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.32, style: .continuous).fill(brand.color))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                    .stroke(Color.accentColor, lineWidth: isSelected ? 2 : 0)
            )
            .accessibilityHidden(true)
    }
}

/// Reusable hover-reveal: fades content in on hover or when `revealed` (e.g. keyboard
/// focus) is true, without removing it from layout or the accessibility tree.
struct RevealOnHoverModifier: ViewModifier {
    let revealed: Bool
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .opacity(revealed || hovering ? 1 : 0)
            .onHover { hovering = $0 }
    }
}

extension View {
    func revealOnHover(when revealed: Bool) -> some View {
        modifier(RevealOnHoverModifier(revealed: revealed))
    }
}

private let orbMeshPoints: [SIMD2<Float>] = [
    .init(x: 0, y: 0), .init(x: 0.5, y: 0), .init(x: 1, y: 0),
    .init(x: 0, y: 0.5), .init(x: 0.5, y: 0.5), .init(x: 1, y: 0.5),
    .init(x: 0, y: 1), .init(x: 0.5, y: 1), .init(x: 1, y: 1)
]

private func orbColors(for theme: OrbTheme) -> [Color] {
    switch theme {
    case .ember:
        return [
            .orange.opacity(0.9), .yellow.opacity(0.65), .red.opacity(0.55),
            .yellow.opacity(0.75), .orange.opacity(1.0), .red.opacity(0.5),
            .red.opacity(0.65), .orange.opacity(0.7), .yellow.opacity(0.85)
        ]
    case .teal:
        return [
            .teal.opacity(0.8), .green.opacity(0.7), .cyan.opacity(0.6),
            .cyan.opacity(0.8), .teal.opacity(0.95), .green.opacity(0.55),
            .green.opacity(0.7), .teal.opacity(0.75), .cyan.opacity(0.85)
        ]
    case .slate:
        return [
            .gray.opacity(0.85), .blue.opacity(0.5), .gray.opacity(0.6),
            Color(red: 0.45, green: 0.55, blue: 0.70).opacity(0.6),
            .gray.opacity(0.95), .gray.opacity(0.55),
            .gray.opacity(0.7), .blue.opacity(0.55),
            Color(red: 0.45, green: 0.55, blue: 0.70).opacity(0.75)
        ]
    }
}

struct OrbThemePreview: View {
    let theme: OrbTheme
    var size: CGFloat = 54

    var body: some View {
        Circle()
            .fill(MeshGradient(width: 3, height: 3, points: orbMeshPoints, colors: orbColors(for: theme)))
            .frame(width: size, height: size)
            .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 0.8))
            .shadow(color: orbColors(for: theme)[4].opacity(0.45), radius: size * 0.18)
            .accessibilityHidden(true)
    }
}

// MARK: - Root

struct SettingsView: View {
    @State private var selectedSection: SettingsSection = .setup

    var body: some View {
        HStack(spacing: 0) {
            // Icon rail: glyphs only, full name in the tooltip / accessibility label.
            VStack(spacing: 6) {
                ForEach(SettingsSection.allCases) { section in
                    let isSelected = selectedSection == section
                    Button {
                        selectedSection = section
                    } label: {
                        Image(systemName: section.systemImage)
                            .font(.system(size: 17))
                            .frame(width: 40, height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(isSelected ? Color.accentColor : Color.clear)
                            )
                            .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(section.displayName)
                    .accessibilityLabel(section.displayName)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                Spacer()
            }
            .padding(10)
            .frame(width: 64)

            Divider()

            Group {
                switch selectedSection {
                case .setup: SetupSettingsSection()
                case .voice: VoiceSettingsSection()
                case .intelligence: IntelligenceSettingsSection()
                case .listening: ListeningSettingsSection()
                case .behaviour: BehaviourSettingsSection()
                case .shortcuts: ShortcutsSettingsSection()
                case .about: AboutSettingsSection()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 720, minHeight: 560)
    }
}

// MARK: - Setup

private struct SetupSettingsSection: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Anything amber still needs you.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SetupChecklistView()
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Five rising bars showing speech-speed level. Visual only; the slider beside it is the control.
struct SpeechGaugeBars: View {
    let level: Int

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<5) { i in
                Capsule()
                    .frame(width: 4, height: CGFloat(6 + i * 4))
                    .foregroundStyle(i < level ? Color.primary : Color.secondary.opacity(0.3))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Voice

private struct VoiceSettingsSection: View {
    @Environment(AppState.self) private var appState
    @State private var ttsApiKey: String = ""
    @State private var showingVoiceSelector = false
    @State private var loadedVoices: [TTSVoice] = []
    @State private var isLoadingVoices = false
    @State private var advancedExpanded = false
    @State private var isEditingSpeed = false
    @FocusState private var speedFocused: Bool

    var body: some View {
        @Bindable var settings = appState.settings

        Form {
            Section {
                DisclosureGroup(isExpanded: $advancedExpanded) {
                    HStack(spacing: 8) {
                        Image(systemName: "server.rack")
                            .foregroundStyle(.secondary)
                            .help("TTS server")
                        TextField("Server URL", text: $settings.ttsBaseURL)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("TTS server URL")
                            .onChange(of: settings.ttsBaseURL) { _, newValue in
                                settings.save()
                                loadVoicesList(baseURL: newValue)
                            }

                        if isLoadingVoices {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Button {
                                loadVoicesList(baseURL: settings.ttsBaseURL)
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.borderless)
                            .help("Refresh voices from API")
                            .accessibilityLabel("Refresh voices")
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "key.fill")
                            .foregroundStyle(.secondary)
                            .help("API key")
                        SecureField("API key (optional)", text: $ttsApiKey)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("TTS API key")
                            .onChange(of: ttsApiKey) { _, newValue in
                                try? KeychainHelper.save(key: settings.ttsApiKeyIdentifier, value: newValue)
                            }
                    }
                } label: {
                    Label("Advanced", systemImage: "server.rack")
                }
            } header: {
                Text("Server")
            }

            Section {
                HStack(spacing: 10) {
                    let activeList = loadedVoices.isEmpty ? ExternalTTSService.fallbackVoices : loadedVoices
                    let currentVoice = activeList.first(where: { $0.shortName == settings.ttsVoice })
                    let flag = currentVoice?.flag ?? "🌐"

                    Button {
                        showingVoiceSelector = true
                    } label: {
                        HStack(spacing: 8) {
                            Text(flag)
                                .font(.system(size: 16))
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color.white.opacity(0.06)))
                            Text(settings.ttsVoice)
                                .font(.system(size: 13, weight: .medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Voice: \(settings.ttsVoice)")

                    Spacer()

                    Button {
                        if appState.isPlayingVoiceDemo {
                            appState.stopVoiceDemo()
                        } else {
                            Task { await appState.demoVoice() }
                        }
                    } label: {
                        Label(
                            appState.isPlayingVoiceDemo ? "Stop" : "Test voice",
                            systemImage: appState.isPlayingVoiceDemo ? "stop.fill" : "play.fill"
                        )
                    }
                    .help("Test voice")
                }

                HStack(spacing: 10) {
                    Text("Speed")
                        .frame(width: 52, alignment: .leading)
                    SpeechGaugeBars(level: min(5, max(1, Int(((settings.speechSpeed - 0.25) / 3.75 * 4).rounded()) + 1)))
                    Slider(value: $settings.speechSpeed, in: 0.25...4.0, step: 0.05, onEditingChanged: { editing in
                        isEditingSpeed = editing
                    })
                    .focused($speedFocused)
                    .onChange(of: settings.speechSpeed) { _, _ in
                        settings.save()
                    }
                    .accessibilityLabel("Speech speed")
                    .accessibilityValue(String(format: "%.2f times", settings.speechSpeed))
                    Text(String(format: "%.2fx", settings.speechSpeed))
                        .font(.caption2)
                        .fontWeight(.medium)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.secondary.opacity(0.12)))
                        .opacity(isEditingSpeed || speedFocused ? 1 : 0)
                        .frame(width: 44)
                }
            } header: {
                Text("Voice")
            }
        }
        .formStyle(.grouped)
        .onAppear {
            ttsApiKey = (try? KeychainHelper.read(key: settings.ttsApiKeyIdentifier)) ?? ""
            loadVoicesList(baseURL: settings.ttsBaseURL)
        }
        .sheet(isPresented: $showingVoiceSelector) {
            VoiceSelectorSheet(
                voices: loadedVoices.isEmpty ? ExternalTTSService.fallbackVoices : loadedVoices,
                selectedVoice: $settings.ttsVoice
            )
        }
    }

    private func loadVoicesList(baseURL: String) {
        isLoadingVoices = true

        Task {
            do {
                let voices = try await ExternalTTSService.fetchVoices(baseURL: baseURL)
                await MainActor.run {
                    self.loadedVoices = voices
                    self.isLoadingVoices = false
                }
            } catch {
                await MainActor.run {
                    self.loadedVoices = ExternalTTSService.fallbackVoices
                    self.isLoadingVoices = false
                }
            }
        }
    }
}

// MARK: - Intelligence

private struct IntelligenceSettingsSection: View {
    @Environment(AppState.self) private var appState

    @State private var showingAddProvider = false
    @State private var showingAddModel = false
    @State private var editingProvider: Provider?
    @State private var editingModel: AIModel?
    @State private var testResults: [UUID: ProviderTestMessage] = [:]
    @State private var testingProviders: Set<UUID> = []
    @AppStorage("oracle.didHoverProviderRow") private var didHoverRow = false

    var body: some View {
        @Bindable var settings = appState.settings

        Form {
            Section {
                if !didHoverRow {
                    Text("Hover a row to edit or test")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                ForEach(settings.providers) { provider in
                    ProviderRow(
                        provider: provider,
                        hasKey: !provider.apiKey.isEmpty,
                        isSelected: provider.id == settings.selectedProvider?.id,
                        isTesting: testingProviders.contains(provider.id),
                        testMessage: testResults[provider.id],
                        onEdit: { editingProvider = provider },
                        onTest: { Task { await testProvider(provider) } },
                        onDelete: { deleteProvider(provider) },
                        onHoverChanged: { didHoverRow = true }
                    )
                }
                .onDelete { indexSet in
                    let ids = Set(indexSet.map { settings.providers[$0].id })
                    removeProviders(ids: ids)
                }

                Button {
                    showingAddProvider = true
                } label: {
                    Label("New provider", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add provider")
            } header: {
                Text("Providers")
            }

            Section {
                ForEach(settings.models) { model in
                    ModelRow(
                        model: model,
                        providerName: providerName(for: model.providerId),
                        providerBaseURL: providerBaseURL(for: model.providerId),
                        onEdit: { editingModel = model },
                        onSetDefault: { setDefault(model) },
                        onDelete: { deleteModel(model) }
                    )
                }
                .onDelete { indexSet in
                    let ids = Set(indexSet.map { settings.models[$0].id })
                    removeModels(ids: ids)
                }

                Button {
                    showingAddModel = true
                } label: {
                    Label("New model", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add model")
            } header: {
                Text("Models")
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editingProvider) { provider in
            ProviderEditor(provider: provider) { updated in
                if let index = settings.providers.firstIndex(where: { $0.id == updated.id }) {
                    settings.providers[index] = updated
                } else {
                    settings.providers.append(updated)
                }
                settings.save()
                editingProvider = nil
            }
        }
        .sheet(isPresented: $showingAddProvider) {
            ProviderEditor(provider: nil) { newProvider in
                settings.providers.append(newProvider)
                settings.save()
                showingAddProvider = false
            }
        }
        .sheet(item: $editingModel) { model in
            ModelEditor(model: model, providers: settings.providers) { updated in
                if let index = settings.models.firstIndex(where: { $0.id == updated.id }) {
                    settings.models[index] = updated
                } else {
                    settings.models.append(updated)
                }
                if updated.isDefault {
                    for i in settings.models.indices {
                        if settings.models[i].id != updated.id {
                            settings.models[i].isDefault = false
                        }
                    }
                    settings.selectedModelId = updated.id
                }
                settings.save()
                editingModel = nil
            }
        }
        .sheet(isPresented: $showingAddModel) {
            ModelEditor(model: nil, providers: settings.providers) { newModel in
                settings.models.append(newModel)
                if newModel.isDefault {
                    for i in settings.models.indices {
                        if settings.models[i].id != newModel.id {
                            settings.models[i].isDefault = false
                        }
                    }
                    settings.selectedModelId = newModel.id
                }
                settings.save()
                showingAddModel = false
            }
        }
    }

    private func providerName(for id: UUID) -> String {
        appState.settings.providers.first { $0.id == id }?.name ?? "Unknown"
    }

    private func providerBaseURL(for id: UUID) -> String {
        appState.settings.providers.first { $0.id == id }?.baseURL ?? ""
    }

    private func deleteProvider(_ provider: Provider) {
        removeProviders(ids: [provider.id])
    }

    private func deleteModel(_ model: AIModel) {
        removeModels(ids: [model.id])
    }

    /// Removing a provider also removes its models and repairs the
    /// selected-model / STT-provider pointers that may have aimed at them.
    private func removeProviders(ids: Set<UUID>) {
        let s = appState.settings
        s.providers.removeAll { ids.contains($0.id) }
        s.models.removeAll { ids.contains($0.providerId) }
        repairSelection()
        if let stt = s.sttProviderId, ids.contains(stt) {
            s.sttProviderId = s.providers.first?.id
        }
        for id in ids { testResults[id] = nil }
        s.save()
    }

    private func removeModels(ids: Set<UUID>) {
        let s = appState.settings
        s.models.removeAll { ids.contains($0.id) }
        repairSelection()
        s.save()
    }

    private func repairSelection() {
        let s = appState.settings
        if let selected = s.selectedModelId, !s.models.contains(where: { $0.id == selected }) {
            s.selectedModelId = s.models.first(where: { $0.isDefault })?.id ?? s.models.first?.id
        }
    }

    private func setDefault(_ model: AIModel) {
        for i in appState.settings.models.indices {
            appState.settings.models[i].isDefault = appState.settings.models[i].id == model.id
        }
        appState.settings.selectedModelId = model.id
        appState.settings.save()
    }

    private func defaultModel(for provider: Provider) -> AIModel? {
        if let model = appState.settings.models.first(where: { $0.providerId == provider.id && $0.isDefault }) {
            return model
        }
        if let selected = appState.settings.selectedModel, selected.providerId == provider.id {
            return selected
        }
        return appState.settings.models.first(where: { $0.providerId == provider.id })
    }

    private func testProvider(_ provider: Provider) async {
        guard !testingProviders.contains(provider.id) else { return }
        guard let model = defaultModel(for: provider) else {
            testResults[provider.id] = ProviderTestMessage(text: "No model for this provider", isError: true)
            return
        }
        testingProviders.insert(provider.id)
        testResults[provider.id] = nil
        defer { testingProviders.remove(provider.id) }
        do {
            let reply = try await LLMService().testConnection(provider: provider, model: model)
            let text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
            testResults[provider.id] = ProviderTestMessage(
                text: text.isEmpty ? "Connected" : text,
                isError: false
            )
        } catch {
            testResults[provider.id] = ProviderTestMessage(text: error.localizedDescription, isError: true)
        }
    }
}

// MARK: - Glyph tile (STT modes + behaviour toggles)

/// Big squircle tile: glyph states the choice, caption reveals on hover/focus/selection.
struct GlyphTile<Icon: View>: View {
    let caption: String
    let helpText: String
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon

    @State private var hovering = false
    @FocusState private var focused: Bool

    private var captionVisible: Bool { hovering || focused || isSelected }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                icon()
                    .font(.system(size: 22))
                    .frame(height: 26)
                Text(caption)
                    .font(.caption)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .opacity(captionVisible ? 1 : 0)
                    .frame(height: 14)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2), lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .focused($focused)
        .onHover { hovering = $0 }
        .help(helpText)
        .accessibilityLabel(helpText)
        .accessibilityValue(isSelected ? "On" : "Off")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Listening

private struct ListeningSettingsSection: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var settings = appState.settings

        Form {
            Section {
                HStack(spacing: 10) {
                    GlyphTile(
                        caption: "On this Mac",
                        helpText: "On-device macOS recognition",
                        isSelected: settings.sttMode == .macOSDefault,
                        action: {
                            settings.sttMode = .macOSDefault
                            settings.save()
                        }
                    ) {
                        HStack(alignment: .bottom, spacing: 3) {
                            Image(systemName: "cpu.fill")
                                .font(.system(size: 20))
                            Image(systemName: "mic.fill")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(settings.sttMode == .macOSDefault ? Color.primary : Color.secondary)
                    }

                    GlyphTile(
                        caption: "Cloud",
                        helpText: "Cloud API provider",
                        isSelected: settings.sttMode == .api,
                        action: {
                            settings.sttMode = .api
                            settings.save()
                        }
                    ) {
                        Image(systemName: "cloud.fill")
                            .foregroundStyle(settings.sttMode == .api ? Color.primary : Color.secondary)
                    }
                }

                if settings.sttMode == .api {
                    Picker("STT Provider", selection: $settings.sttProviderId) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(settings.providers) { provider in
                            Text(provider.name).tag(Optional(provider.id))
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: settings.sttProviderId) { _, _ in
                        settings.save()
                    }

                    TextField("STT model ID", text: $settings.sttModel)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Speech to text model")
                        .onChange(of: settings.sttModel) { _, _ in
                            settings.save()
                        }

                    Text("Common: gpt-4o-transcribe · whisper-1")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("On-device macOS recognition")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Listening")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Behaviour

/// Timeout ring gauge: arc shows position in the 10...120s range.
struct TimeoutRing: View {
    let fraction: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(Color.primary.opacity(0.8), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "clock.fill")
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

/// Mini-orb card. The mesh snapshot comes alive (scale/saturation) on hover, focus, or selection;
/// the name label only shows then too.
struct OrbThemeCard: View {
    let theme: OrbTheme
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var hovering = false
    @FocusState private var focused: Bool

    private var alive: Bool { hovering || focused || isSelected }

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                OrbThemePreview(theme: theme, size: 52)
                    .scaleEffect(alive ? 1.07 : 1)
                    .saturation(alive ? 1.12 : 0.85)
                    .opacity(alive ? 1 : 0.92)
                    .overlay(
                        Circle().stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                    )
                Text(theme.displayName)
                    .font(.caption)
                    .opacity(alive ? 1 : 0)
                    .frame(height: 14)
            }
        }
        .buttonStyle(.plain)
        .focused($focused)
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.18), value: alive)
        .help(theme.displayName)
        .accessibilityLabel(theme.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct BehaviourSettingsSection: View {
    @Environment(AppState.self) private var appState
    @State private var isEditingTemperature = false
    @FocusState private var temperatureFocused: Bool
    @State private var promptExpanded = false

    /// Steel gray-blue at 0 blending to ember orange-red at 2.
    private var temperatureColor: Color {
        let t = min(1, max(0, appState.settings.temperature / 2))
        return Color(
            red: 0.55 + (0.95 - 0.55) * t,
            green: 0.60 + (0.35 - 0.60) * t,
            blue: 0.68 + (0.12 - 0.68) * t
        )
    }

    private var promptFirstLine: String {
        appState.settings.customSystemPrompt.components(separatedBy: "\n").first ?? ""
    }

    private var promptLineCount: Int {
        let text = appState.settings.customSystemPrompt
        return text.isEmpty ? 0 : text.components(separatedBy: "\n").count
    }

    var body: some View {
        @Bindable var settings = appState.settings

        Form {
            Section {
                HStack(spacing: 10) {
                    GlyphTile(
                        caption: "Speak aloud",
                        helpText: settings.speakResponses ? "Speak responses aloud, on" : "Speak responses aloud, off",
                        isSelected: settings.speakResponses,
                        action: {
                            settings.speakResponses.toggle()
                            settings.save()
                        }
                    ) {
                        Image(systemName: settings.speakResponses ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .foregroundStyle(settings.speakResponses ? Color.accentColor : Color.secondary)
                    }

                    GlyphTile(
                        caption: "Listen again",
                        helpText: settings.autoListenAfterSpeaking ? "Listen again after speaking, on" : "Listen again after speaking, off",
                        isSelected: settings.autoListenAfterSpeaking,
                        action: {
                            settings.autoListenAfterSpeaking.toggle()
                            settings.save()
                        }
                    ) {
                        ZStack {
                            Image(systemName: "ear.fill")
                                .foregroundStyle(settings.autoListenAfterSpeaking ? Color.accentColor : Color.secondary)
                            if !settings.autoListenAfterSpeaking {
                                Rectangle()
                                    .frame(width: 26, height: 2.5)
                                    .foregroundStyle(Color.secondary)
                                    .rotationEffect(.degrees(-45))
                            }
                        }
                    }
                }
            } header: {
                Text("Replies")
            }

            Section {
                HStack(spacing: 10) {
                    TimeoutRing(fraction: (settings.inactivityTimeout - 10) / 110)
                    Text("Wait")
                        .frame(width: 52, alignment: .leading)
                    Slider(value: $settings.inactivityTimeout, in: 10...120, step: 5)
                        .onChange(of: settings.inactivityTimeout) { _, _ in
                            settings.save()
                        }
                        .accessibilityLabel("Inactivity timeout")
                        .accessibilityValue("\(Int(settings.inactivityTimeout)) seconds")
                    Text("\(Int(settings.inactivityTimeout))s")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 36)
                }

                HStack(spacing: 10) {
                    Image(systemName: "snowflake")
                        .foregroundStyle(.secondary)
                        .help("Cooler")
                    Slider(value: $settings.temperature, in: 0...2, step: 0.05, onEditingChanged: { editing in
                        isEditingTemperature = editing
                    })
                    .tint(temperatureColor)
                    .focused($temperatureFocused)
                    .onChange(of: settings.temperature) { _, _ in
                        settings.save()
                    }
                    .accessibilityLabel("Temperature")
                    .accessibilityValue(String(format: "%.2f", settings.temperature))
                    Image(systemName: "flame.fill")
                        .foregroundStyle(temperatureColor)
                        .help("Hotter")
                    Text(String(format: "%.2f", settings.temperature))
                        .font(.caption2)
                        .fontWeight(.medium)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.secondary.opacity(0.12)))
                        .opacity(isEditingTemperature || temperatureFocused ? 1 : 0)
                        .frame(width: 44)
                }

                HStack(spacing: 8) {
                    Button {
                        settings.temperature = 0.3
                        settings.save()
                    } label: {
                        Image(systemName: "snowflake.fill")
                            .font(.system(size: 11))
                            .padding(6)
                            .background(Capsule().fill(Color.secondary.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .help("Creativity 0.30")
                    .accessibilityLabel("Temperature preset 0.30")

                    Button {
                        settings.temperature = 0.7
                        settings.save()
                    } label: {
                        Image(systemName: "gauge")
                            .font(.system(size: 11))
                            .padding(6)
                            .background(Capsule().fill(Color.secondary.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .help("Creativity 0.70")
                    .accessibilityLabel("Temperature preset 0.70")

                    Button {
                        settings.temperature = 1.3
                        settings.save()
                    } label: {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .padding(6)
                            .background(Capsule().fill(Color.secondary.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .help("Creativity 1.30")
                    .accessibilityLabel("Temperature preset 1.30")

                    Spacer()
                }
            } header: {
                Text("Timing & creativity")
            }

            Section {
                HStack(spacing: 20) {
                    ForEach(OrbTheme.allCases) { theme in
                        OrbThemeCard(theme: theme, isSelected: settings.orbTheme == theme) {
                            settings.orbTheme = theme
                            settings.save()
                        }
                    }
                    Spacer()
                }
            } header: {
                Text("Orb")
            }

            Section {
                if promptExpanded {
                    TextEditor(text: $settings.customSystemPrompt)
                        .frame(minHeight: 84)
                        .font(.system(size: 12))
                        .accessibilityLabel("Custom system prompt")
                        .onChange(of: settings.customSystemPrompt) { _, _ in
                            settings.save()
                        }

                    HStack {
                        Text("Leave empty for the default prompt.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Reset") {
                            settings.customSystemPrompt = ""
                            settings.save()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .help("Reset to the default prompt")
                        Button("Done") {
                            promptExpanded = false
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    }
                } else {
                    Button {
                        promptExpanded = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "scroll.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(.secondary)
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.secondary.opacity(0.10)))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(settings.customSystemPrompt.isEmpty ? "Default prompt" : promptFirstLine)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                Text(settings.customSystemPrompt.isEmpty ? "Tap to write your own" : "Tap to edit")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !settings.customSystemPrompt.isEmpty {
                                Text("\(settings.customSystemPrompt.count) chars · \(promptLineCount) lines")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.secondary.opacity(0.12)))
                            }
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.06)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    Color.secondary.opacity(0.45),
                                    style: StrokeStyle(lineWidth: 1, dash: settings.customSystemPrompt.isEmpty ? [5, 4] : [])
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("System prompt")
                    .accessibilityHint("Tap to edit")
                }
            } header: {
                Text("System prompt")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Shortcuts

private struct ShortcutsSettingsSection: View {
    private var accessibilityTrusted: Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": false] as CFDictionary)
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "keyboard")
                        .foregroundStyle(.secondary)
                    Text("Global shortcut")
                    Spacer()
                    ShortcutRecorderView(name: .toggleOracle)
                        .frame(width: 180, height: 28)
                }

                if accessibilityTrusted {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Accessibility is on")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Needs Accessibility permission")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                                NSWorkspace.shared.open(url)
                            }
                        } label: {
                            Label("Open Settings", systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .help("Open Accessibility settings")
                    }
                }
            } header: {
                Text("Shortcuts")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - About

private struct AboutSettingsSection: View {
    @Environment(AppState.self) private var appState

    private var versionString: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                OrbThemePreview(theme: appState.settings.orbTheme, size: 76)

                Text("Oracle")
                    .font(.title2.bold())

                if let versionString {
                    Text("Version \(versionString)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("What Siri should've been.")
                    .foregroundStyle(.secondary)

                HStack(spacing: 16) {
                    Link(destination: URL(string: "https://github.com/Abhinav-Prabhakar/Oracle")!) {
                        Label("GitHub", systemImage: "link")
                    }
                    Link(destination: URL(string: "https://github.com/rany2/openai-edge-tts")!) {
                        Label("openai-edge-tts", systemImage: "link")
                    }
                }
                .font(.callout)

                Text("Voices: your own openai-edge-tts server")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text("MIT licence")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        }
    }
}

// MARK: - Rows

struct ProviderRow: View {
    let provider: Provider
    let hasKey: Bool
    let isSelected: Bool
    let isTesting: Bool
    let testMessage: ProviderTestMessage?
    let onEdit: () -> Void
    let onTest: () -> Void
    let onDelete: () -> Void
    let onHoverChanged: () -> Void

    @FocusState private var focusedAction: Action?

    private enum Action: Hashable {
        case edit, test
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ProviderMonogram(name: provider.name, baseURL: provider.baseURL, isSelected: isSelected)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(provider.name)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                        Circle()
                            .fill(hasKey ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                            .help(hasKey ? "API key saved" : "No API key saved")
                            .accessibilityHidden(true)
                    }
                    Text(provider.baseURL)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                // Tray reserves its space (no layout shift); fades in on hover/focus.
                HStack(spacing: 6) {
                    if isTesting {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Button(action: onTest) {
                            Image(systemName: "bolt.fill")
                        }
                        .buttonStyle(.borderless)
                        .focused($focusedAction, equals: .test)
                        .help("Test connection")
                        .accessibilityLabel("Test \(provider.name) connection")
                    }
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(.borderless)
                    .focused($focusedAction, equals: .edit)
                    .help("Edit provider")
                    .accessibilityLabel("Edit \(provider.name)")
                }
                .padding(4)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.secondary.opacity(0.12)))
                .revealOnHover(when: focusedAction != nil || isTesting)
            }

            if let testMessage {
                HStack(spacing: 4) {
                    Image(systemName: testMessage.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.system(size: 10))
                    Text(testMessage.text)
                        .font(.caption2)
                        .lineLimit(1)
                }
                .foregroundStyle(testMessage.isError ? Color.orange : Color.green)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill((testMessage.isError ? Color.orange : Color.green).opacity(0.12)))
                .help(testMessage.text)
                .accessibilityLabel(testMessage.text)
            }
        }
        .padding(.vertical, 4)
        .onHover { hovering in
            if hovering { onHoverChanged() }
        }
        .contextMenu {
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            if !isTesting {
                Button(action: onTest) {
                    Label("Test connection", systemImage: "bolt.fill")
                }
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

struct ModelRow: View {
    let model: AIModel
    let providerName: String
    let providerBaseURL: String
    let onEdit: () -> Void
    let onSetDefault: () -> Void
    let onDelete: () -> Void

    @FocusState private var focusedAction: Action?

    private enum Action: Hashable {
        case edit, setDefault
    }

    var body: some View {
        HStack(spacing: 10) {
            ProviderMonogram(name: providerName, baseURL: providerBaseURL, size: 28)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(model.displayName)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .accessibilityLabel(model.isDefault ? "\(model.displayName), default model" : model.displayName)
                    if model.isDefault {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 7, height: 7)
                            .help("Default model")
                            .accessibilityHidden(true)
                    }
                }
                Text("\(providerName) — \(model.modelId)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                if !model.isDefault {
                    Button(action: onSetDefault) {
                        Image(systemName: "star")
                    }
                    .buttonStyle(.borderless)
                    .focused($focusedAction, equals: .setDefault)
                    .help("Set as default")
                    .accessibilityLabel("Set \(model.displayName) as default")
                }
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)
                .focused($focusedAction, equals: .edit)
                .help("Edit model")
                .accessibilityLabel("Edit \(model.displayName)")
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.secondary.opacity(0.12)))
            .revealOnHover(when: focusedAction != nil)
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            if !model.isDefault {
                Button(action: onSetDefault) {
                    Label("Set as default", systemImage: "star")
                }
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Editors

struct ProviderEditor: View {
    let provider: Provider?
    let onSave: (Provider) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var baseURL: String = ""
    @State private var apiKey: String = ""
    @State private var presetName: String = "Custom"

    private static let presets: [ProviderPreset] = [
        ProviderPreset(name: "OpenAI", baseURL: "https://api.openai.com/v1"),
        ProviderPreset(name: "OpenRouter", baseURL: "https://openrouter.ai/api/v1"),
        ProviderPreset(name: "Groq", baseURL: "https://api.groq.com/openai/v1"),
        ProviderPreset(name: "Together", baseURL: "https://api.together.xyz/v1"),
        ProviderPreset(name: "DeepSeek", baseURL: "https://api.deepseek.com/v1"),
        ProviderPreset(name: "Ollama (local)", baseURL: "http://localhost:11434/v1"),
        ProviderPreset(name: "LM Studio (local)", baseURL: "http://localhost:1234/v1")
    ]

    var body: some View {
        VStack(spacing: 16) {
            Text(provider == nil ? "Add provider" : "Edit provider")
                .font(.headline)

            Form {
                Picker("Preset", selection: $presetName) {
                    Text("Custom").tag("Custom")
                    ForEach(Self.presets) { preset in
                        Text(preset.name).tag(preset.name)
                    }
                }
                .onChange(of: presetName) { _, newValue in
                    if let preset = Self.presets.first(where: { $0.name == newValue }) {
                        name = preset.name
                        baseURL = preset.baseURL
                    }
                }
                TextField("Name", text: $name)
                TextField("Base URL", text: $baseURL)
                    .textContentType(.URL)
                SecureField("API key", text: $apiKey)
            }
            .frame(width: 360)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    let p = provider ?? Provider(name: name, baseURL: baseURL)
                    var updated = p
                    updated.name = name
                    updated.baseURL = baseURL
                    try? KeychainHelper.save(key: updated.apiKeyIdentifier, value: apiKey)
                    onSave(updated)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.isEmpty || baseURL.isEmpty)
            }
        }
        .padding()
        .frame(width: 420)
        .onAppear {
            if let p = provider {
                name = p.name
                baseURL = p.baseURL
                apiKey = (try? KeychainHelper.read(key: p.apiKeyIdentifier)) ?? ""
                presetName = Self.presets.first(where: { $0.baseURL == p.baseURL })?.name ?? "Custom"
            }
        }
    }
}

struct ModelEditor: View {
    let model: AIModel?
    let providers: [Provider]
    let onSave: (AIModel) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var providerId: UUID?
    @State private var modelId: String = ""
    @State private var displayName: String = ""
    @State private var isDefault: Bool = false
    @State private var fetchedModelIDs: [String] = []
    @State private var fetchedSelection: String?
    @State private var isFetchingModels = false
    @State private var fetchErrorMessage: String?

    var body: some View {
        VStack(spacing: 16) {
            Text(model == nil ? "Add model" : "Edit model")
                .font(.headline)

            Form {
                Picker("Provider", selection: $providerId) {
                    ForEach(providers) { provider in
                        Text(provider.name).tag(Optional(provider.id))
                    }
                }
                TextField("Model ID", text: $modelId)
                    .textFieldStyle(.roundedBorder)

                if !fetchedModelIDs.isEmpty {
                    Picker("Fetched models", selection: $fetchedSelection) {
                        Text("Choose…").tag(Optional<String>.none)
                        ForEach(fetchedModelIDs, id: \.self) { id in
                            Text(id).tag(Optional(id))
                        }
                    }
                    .onChange(of: fetchedSelection) { _, newValue in
                        if let newValue {
                            modelId = newValue
                        }
                    }
                }

                TextField("Display Name", text: $displayName)
                    .textFieldStyle(.roundedBorder)
                Toggle("Set as Default", isOn: $isDefault)

                if let fetchErrorMessage {
                    Text(fetchErrorMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                        .help(fetchErrorMessage)
                }
            }
            .frame(width: 360)

            HStack {
                Button(isFetchingModels ? "Fetching…" : "Fetch models from provider") {
                    Task { await fetchModels() }
                }
                .disabled(providerId == nil || isFetchingModels)
                if isFetchingModels {
                    ProgressView().controlSize(.small)
                }
                Spacer()
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    guard let pid = providerId else { return }
                    let m = model ?? AIModel(providerId: pid, modelId: modelId)
                    var updated = m
                    updated.providerId = pid
                    updated.modelId = modelId
                    updated.displayName = displayName.isEmpty ? modelId : displayName
                    updated.isDefault = isDefault
                    onSave(updated)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(providerId == nil || modelId.isEmpty)
            }
        }
        .padding()
        .frame(width: 420)
        .onAppear {
            if let m = model {
                providerId = m.providerId
                modelId = m.modelId
                displayName = m.displayName
                isDefault = m.isDefault
            } else if let first = providers.first {
                providerId = first.id
            }
        }
    }

    private func fetchModels() async {
        guard let pid = providerId,
              let provider = providers.first(where: { $0.id == pid }) else { return }
        isFetchingModels = true
        fetchErrorMessage = nil
        defer { isFetchingModels = false }
        do {
            let ids = try await LLMService().fetchModelIDs(provider: provider)
            fetchedModelIDs = ids
            if ids.isEmpty {
                fetchErrorMessage = "No models returned by this provider."
            }
        } catch {
            fetchedModelIDs = []
            fetchErrorMessage = error.localizedDescription
        }
    }
}

// MARK: - Shortcut recorder

struct ShortcutRecorderView: NSViewRepresentable {
    let name: KeyboardShortcuts.Name

    func makeNSView(context: Context) -> KeyboardShortcuts.RecorderCocoa {
        KeyboardShortcuts.RecorderCocoa(for: name)
    }

    func updateNSView(_ nsView: KeyboardShortcuts.RecorderCocoa, context: Context) {}
}

// MARK: - Voice picker (ported as-is: search, gender filter, preview)

struct VoiceSelectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    let voices: [TTSVoice]
    @Binding var selectedVoice: String

    @State private var searchQuery = ""
    @State private var genderFilter = "All"
    @State private var playingVoice: String? = nil

    private let genders = ["All", "Female", "Male"]

    var filteredVoices: [TTSVoice] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return voices.filter { voice in
            if genderFilter != "All" && voice.gender.lowercased() != genderFilter.lowercased() {
                return false
            }
            if query.isEmpty { return true }
            return voice.shortName.lowercased().contains(query) ||
                   voice.localizedLanguage.lowercased().contains(query) ||
                   voice.localizedCountry.lowercased().contains(query) ||
                   voice.gender.lowercased().contains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("TTS voice")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button("Done") {
                    appState.audioPlayer.stop()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
            .background(Color.black.opacity(0.15))

            // Search Bar & Gender Picker
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Filter by name, language, gender…", text: $searchQuery)
                        .textFieldStyle(.plain)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))

                Picker("", selection: $genderFilter) {
                    ForEach(genders, id: \.self) { g in
                        Text(g).tag(g)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding()

            Divider()

            // Scrollable List
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if filteredVoices.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "waveform.badge.exclamationmark")
                                .font(.system(size: 32))
                                .foregroundStyle(.secondary)
                            Text("No Voices Found")
                                .font(.headline)
                            Text("Try adjusting your search query or gender filter.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 40)
                        .frame(maxWidth: .infinity)
                    } else {
                        ForEach(filteredVoices) { voice in
                            VoiceItemRow(
                                voice: voice,
                                isSelected: selectedVoice == voice.shortName,
                                isPlaying: playingVoice == voice.shortName,
                                onSelect: {
                                    selectedVoice = voice.shortName
                                    appState.settings.save()
                                },
                                onPlayPreview: {
                                    playPreview(for: voice)
                                }
                            )
                            Divider()
                        }
                    }
                }
            }
            .frame(maxHeight: 400)
        }
        .frame(width: 450, height: 500)
        .onDisappear {
            appState.audioPlayer.stop()
        }
    }

    private func playPreview(for voice: TTSVoice) {
        if playingVoice == voice.shortName {
            appState.audioPlayer.stop()
            playingVoice = nil
            return
        }

        playingVoice = voice.shortName
        Task {
            do {
                let demoText = "Hello! This is a test of the \(voice.localizedLanguage) voice."
                let apiKey = (try? KeychainHelper.read(key: appState.settings.ttsApiKeyIdentifier)) ?? ""
                let audioData = try await ExternalTTSService.synthesize(
                    text: demoText,
                    baseURL: appState.settings.ttsBaseURL,
                    apiKey: apiKey.isEmpty ? nil : apiKey,
                    voice: voice.shortName,
                    speed: appState.settings.speechSpeed
                )
                try await appState.audioPlayer.play(data: audioData)
            } catch {
                appState.showError(title: "Preview Error", message: error.localizedDescription)
            }
            await MainActor.run {
                if playingVoice == voice.shortName {
                    playingVoice = nil
                }
            }
        }
    }
}

/// Animated bars shown while a voice preview is playing.
struct MiniWaveBars: View {
    @State private var phase = 0.0
    private let baseHeights: [CGFloat] = [8, 15, 10, 17]

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(baseHeights.indices, id: \.self) { i in
                Capsule()
                    .frame(width: 3, height: barHeight(i))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .frame(height: 18)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true)) {
                phase = 1.0
            }
        }
        .accessibilityHidden(true)
    }

    private func barHeight(_ i: Int) -> CGFloat {
        let wave = sin(phase * .pi * 2 + Double(i) * 1.2)
        return baseHeights[i] * CGFloat(0.75 + 0.25 * wave)
    }
}

struct VoiceItemRow: View {
    let voice: TTSVoice
    let isSelected: Bool
    let isPlaying: Bool
    let onSelect: () -> Void
    let onPlayPreview: () -> Void

    @State private var hovering = false
    @FocusState private var playFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Flag hero
            Text(voice.flag)
                .font(.system(size: 24))
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.white.opacity(0.06)))

            // Description
            VStack(alignment: .leading, spacing: 2) {
                Text(voice.shortName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
                Text(voice.description)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isPlaying {
                MiniWaveBars()
            } else {
                // Play reveals on hover/focus; space reserved, stays in the a11y tree.
                Button {
                    onPlayPreview()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.primary)
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .focused($playFocused)
                .opacity(hovering || playFocused ? 1 : 0)
                .help("Play preview")
                .accessibilityLabel("Play preview of \(voice.shortName)")
            }

            // Select indicator
            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
                    .font(.system(size: 16))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .background(isSelected ? Color.accentColor.opacity(0.06) : Color.clear)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .onHover { hovering = $0 }
        .onTapGesture {
            onSelect()
        }
        .accessibilityLabel("\(voice.shortName), \(voice.description)\(isSelected ? ", selected" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

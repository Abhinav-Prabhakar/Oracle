import SwiftUI
import AppKit
import KeyboardShortcuts

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var showingAddProvider = false
    @State private var showingAddModel = false
    @State private var editingProvider: Provider?
    @State private var editingModel: AIModel?
    
    @State private var ttsApiKey: String = ""
    @State private var showingVoiceSelector = false
    @State private var loadedVoices: [TTSVoice] = []
    @State private var isLoadingVoices = false
    
    var body: some View {
        @Bindable var settings = appState.settings
        
        Form {
            Section {
                HStack(spacing: 8) {
                    TextField("API Base URL", text: $settings.ttsBaseURL)
                        .textFieldStyle(.roundedBorder)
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
                    }
                }

                SecureField("API Key (Optional)", text: $ttsApiKey)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: ttsApiKey) { _, newValue in
                        try? KeychainHelper.save(key: settings.ttsApiKeyIdentifier, value: newValue)
                    }

                HStack {
                    Text("Voice")
                    Spacer()
                    
                    let activeList = loadedVoices.isEmpty ? ExternalTTSService.fallbackVoices : loadedVoices
                    let currentVoice = activeList.first(where: { $0.shortName == settings.ttsVoice })
                    let flag = currentVoice?.flag ?? "🌐"
                    
                    Button {
                        showingVoiceSelector = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(flag)
                                .font(.system(size: 16))
                            Text(settings.ttsVoice)
                                .font(.system(size: 13, weight: .medium))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    Text("Speed")
                    Slider(value: $settings.speechSpeed, in: 0.25...4.0, step: 0.05)
                        .onChange(of: settings.speechSpeed) { _, _ in
                            settings.save()
                        }
                    Text(String(format: "%.2fx", settings.speechSpeed))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 40)
                }

                HStack {
                    Text("Timeout")
                    Slider(value: $settings.inactivityTimeout, in: 10...120, step: 5)
                        .onChange(of: settings.inactivityTimeout) { _, _ in
                            settings.save()
                        }
                    Text("\(Int(settings.inactivityTimeout))s")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 40)
                }
            } header: {
                Text("Text-to-Speech (openai-edge-tts)")
            }
            
            Section {
                ForEach(settings.providers) { provider in
                    ProviderRow(provider: provider) {
                        editingProvider = provider
                    }
                }
                .onDelete { indexSet in
                    settings.providers.remove(atOffsets: indexSet)
                    settings.save()
                }
                
                Button("Add Provider") {
                    showingAddProvider = true
                }
            } header: {
                Text("LLM Providers")
            }
            
            Section {
                ForEach(settings.models) { model in
                    ModelRow(model: model, providerName: providerName(for: model.providerId)) {
                        editingModel = model
                    }
                }
                .onDelete { indexSet in
                    settings.models.remove(atOffsets: indexSet)
                    settings.save()
                }
                
                Button("Add Model") {
                    showingAddModel = true
                }
            } header: {
                Text("Models")
            }
            
            Section {
                Picker("STT Mode", selection: $settings.sttMode) {
                    ForEach(STTMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.menu)

                if settings.sttMode == .api {
                    Picker("STT Provider", selection: $settings.sttProviderId) {
                        Text("None").tag(Optional<UUID>.none)
                        ForEach(settings.providers) { provider in
                            Text(provider.name).tag(Optional(provider.id))
                        }
                    }
                    .pickerStyle(.menu)

                    TextField("STT Model ID", text: $settings.sttModel)
                        .textFieldStyle(.roundedBorder)
                } else {
                    Text("Uses on-device macOS speech recognition.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Speech-to-Text")
            }
            
            Section {
                HStack {
                    Text("Global Shortcut")
                    Spacer()
                    ShortcutRecorderView(name: .toggleOracle)
                        .frame(width: 160, height: 24)
                }
            } header: {
                Text("Shortcuts")
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, minHeight: 500)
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
    
    private func providerName(for id: UUID) -> String {
        appState.settings.providers.first { $0.id == id }?.name ?? "Unknown"
    }
}

struct ProviderRow: View {
    let provider: Provider
    let onEdit: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.name)
                    .font(.system(size: 13, weight: .medium))
                Text(provider.baseURL)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button("Edit") { onEdit() }
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

struct ModelRow: View {
    let model: AIModel
    let providerName: String
    let onEdit: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.displayName)
                    .font(.system(size: 13, weight: .medium))
                Text("\(providerName) — \(model.modelId)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if model.isDefault {
                Text("Default")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.15))
                    .clipShape(Capsule())
            }
            Spacer()
            Button("Edit") { onEdit() }
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

struct ProviderEditor: View {
    let provider: Provider?
    let onSave: (Provider) -> Void
    
    @State private var name: String = ""
    @State private var baseURL: String = ""
    @State private var apiKey: String = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text(provider == nil ? "Add Provider" : "Edit Provider")
                .font(.headline)
            
            Form {
                TextField("Name", text: $name)
                TextField("Base URL", text: $baseURL)
                    .textContentType(.URL)
                SecureField("API Key", text: $apiKey)
            }
            .frame(width: 360)
            
            HStack {
                Button("Cancel", role: .cancel) {
                    // dismiss handled by presentation
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Save") {
                    let p = provider ?? Provider(name: name, baseURL: baseURL)
                    var updated = p
                    updated.name = name
                    updated.baseURL = baseURL
                    try? KeychainHelper.save(key: updated.apiKeyIdentifier, value: apiKey)
                    onSave(updated)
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
            }
        }
    }
}

struct ModelEditor: View {
    let model: AIModel?
    let providers: [Provider]
    let onSave: (AIModel) -> Void
    
    @State private var providerId: UUID?
    @State private var modelId: String = ""
    @State private var displayName: String = ""
    @State private var isDefault: Bool = false
    
    var body: some View {
        VStack(spacing: 20) {
            Text(model == nil ? "Add Model" : "Edit Model")
                .font(.headline)
            
            Form {
                Picker("Provider", selection: $providerId) {
                    ForEach(providers) { provider in
                        Text(provider.name).tag(Optional(provider.id))
                    }
                }
                TextField("Model ID", text: $modelId)
                    .textFieldStyle(.roundedBorder)
                TextField("Display Name", text: $displayName)
                    .textFieldStyle(.roundedBorder)
                Toggle("Set as Default", isOn: $isDefault)
            }
            .frame(width: 360)
            
            HStack {
                Button("Cancel", role: .cancel) { }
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
}

struct ShortcutRecorderView: NSViewRepresentable {
    let name: KeyboardShortcuts.Name
    
    func makeNSView(context: Context) -> KeyboardShortcuts.RecorderCocoa {
        KeyboardShortcuts.RecorderCocoa(for: name)
    }
    
    func updateNSView(_ nsView: KeyboardShortcuts.RecorderCocoa, context: Context) {}
}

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

struct VoiceItemRow: View {
    let voice: TTSVoice
    let isSelected: Bool
    let isPlaying: Bool
    let onSelect: () -> Void
    let onPlayPreview: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Flag
            Text(voice.flag)
                .font(.system(size: 24))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(0.05)))
            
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
            
            // Test Button
            Button {
                onPlayPreview()
            } label: {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.primary)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
            
            // Select Indicator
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
        .onTapGesture {
            onSelect()
        }
    }
}

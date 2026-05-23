import Foundation
import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.abhinav.oracle", category: "AppState")

@Observable
@MainActor
final class AppState {
    var assistantState: AssistantState = .idle
    var messages: [ConversationMessage] = []
    var isPanelVisible = false
    var currentError: OracleError?
    var pendingToolConfirmation: ToolConfirmationRequest?
    var onPanelDismissed: (() -> Void)? = nil
    
    // Track tool execution status for UI display, keyed by tool call ID
    var toolExecutionStatus: [String: ToolExecutionStatus] = [:]
    var isPlayingVoiceDemo = false
    
    let settings = AppSettings()
    private let audioRecorder = AudioRecorder()
    let audioPlayer = AudioPlayerService()
    private let llm = LLMService()
    private let toolExecutor = ToolExecutor()
    private var inactivityTimer: Timer?
    private var listeningVolumeTimer: Timer?
    private var silenceTimer: Timer?
    private var lastSoundTime: Date = Date()
    
    // MARK: - Panel Control
    
    func togglePanel() {
        if isPanelVisible {
            dismissPanel()
        } else {
            showPanel()
        }
    }
    
    func showPanel() {
        isPanelVisible = true
        resetInactivityTimer()
    }
    
    func dismissPanel() {
        isPanelVisible = false
        cancelInactivityTimer()
        stopListening()
        audioPlayer.stop()
        messages.removeAll()
        assistantState = .idle
        pendingToolConfirmation = nil
        toolExecutionStatus.removeAll()
        onPanelDismissed?()
    }
    
    func resetInactivityTimer() {
        cancelInactivityTimer()
        guard settings.inactivityTimeout > 0 else { return }
        inactivityTimer = Timer.scheduledTimer(withTimeInterval: settings.inactivityTimeout, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.dismissPanel()
            }
        }
    }
    
    private func cancelInactivityTimer() {
        inactivityTimer?.invalidate()
        inactivityTimer = nil
    }
    
    func userActivityOccurred() {
        resetInactivityTimer()
    }
    
    // MARK: - Listening
    
    func startListening() async {
        guard isPanelVisible else {
            logger.warning("startListening called but panel is not visible")
            return
        }
        userActivityOccurred()
        
        do {
            logger.info("Starting listening...")
            assistantState = .listening(volume: 0)
            try await audioRecorder.startRecording()
            
            // Poll volume for waveform visualization and silence detection
            lastSoundTime = Date()
            listeningVolumeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard case .listening = self?.assistantState else { return }
                    let volume = self?.audioRecorder.currentDecibelLevel ?? 0
                    self?.assistantState = .listening(volume: volume)
                    
                    if volume > 0.08 {
                        self?.lastSoundTime = Date()
                    }
                }
            }
            
            // Auto-stop after 4 seconds of silence
            silenceTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard case .listening = self?.assistantState else { return }
                    guard let self = self else { return }
                    let silenceDuration = Date().timeIntervalSince(self.lastSoundTime)
                    if silenceDuration > 2.0 {
                        self.silenceTimer?.invalidate()
                        self.silenceTimer = nil
                        await self.finishListening()
                    }
                }
            }
        } catch {
            logger.error("Failed to start listening: \(error.localizedDescription)")
            showError(title: "Microphone Error", message: error.localizedDescription)
            assistantState = .idle
        }
    }
    
    func stopListening() {
        logger.info("Stopping listening")
        listeningVolumeTimer?.invalidate()
        listeningVolumeTimer = nil
        silenceTimer?.invalidate()
        silenceTimer = nil
        audioRecorder.stopRecording()
    }
    
    func finishListening() async {
        logger.info("Finishing listening, beginning transcription")
        stopListening()
        assistantState = .transcribing(preview: "")
        userActivityOccurred()
        
        guard let audioURL = audioRecorder.recordedFileURL else {
            logger.error("No audio file was created")
            showError(title: "Recording Error", message: "No audio file was created.")
            assistantState = .idle
            return
        }
        
        do {
            let text: String
            switch settings.sttMode {
            case .macOSDefault:
                let stream = SpeechRecognitionService.transcribeWithMacOSStream(audioURL: audioURL)
                var finalText = ""
                for try await partial in stream {
                    finalText = partial
                    assistantState = .transcribing(preview: partial)
                    userActivityOccurred()
                }
                text = finalText
            case .api:
                text = try await SpeechRecognitionService.transcribe(
                    audioURL: audioURL,
                    provider: settings.sttProvider,
                    model: settings.sttModel
                )
            }

            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                logger.info("Transcription was empty")
                assistantState = .idle
                return
            }

            logger.info("Transcription received: \(text)")
            await processUserMessage(text)
        } catch {
            logger.error("Transcription failed: \(error.localizedDescription)")
            showError(title: "Transcription Failed", message: error.localizedDescription)
            assistantState = .idle
        }
    }
    
    // MARK: - Message Processing
    
    func processUserMessage(_ text: String) async {
        userActivityOccurred()
        let userMessage = ConversationMessage(role: .user, content: text)
        messages.append(userMessage)
        
        await streamLLMResponse()
    }
    
    func streamLLMResponse() async {
        guard let provider = settings.selectedProvider,
              let model = settings.selectedModel else {
            showError(title: "No Model Selected", message: "Please configure an LLM provider and model in Settings.")
            assistantState = .idle
            return
        }
        
        assistantState = .thinking
        userActivityOccurred()
        logger.info("Starting LLM stream with model \(model.modelId)")
        
        // Convert messages to LLM format, preserving tool calls and tool call IDs
        let history: [LLMMessage] = messages.map { msg in
            var llmMsg = LLMMessage(role: msg.role.rawValue, content: msg.content)
            if let toolCalls = msg.toolCalls {
                llmMsg.toolCalls = toolCalls.map { tc in
                    LLMToolCall(
                        id: tc.id,
                        type: "function",
                        function: LLMToolFunction(name: tc.name, arguments: tc.arguments)
                    )
                }
            }
            if let toolCallId = msg.toolCallId {
                llmMsg.toolCallId = toolCallId
            }
            return llmMsg
        }
        
        let assistantMessage = ConversationMessage(role: .assistant, content: "", isStreaming: true)
        messages.append(assistantMessage)
        
        do {
            let stream = try await llm.streamChat(
                messages: history,
                provider: provider,
                model: model,
                tools: ToolDefinition.allTools
            )
            
            var collectedContent = ""
            // Track tool calls by index to avoid duplication
            var streamingToolCalls: [Int: ToolCall] = [:]
            
            for try await delta in stream {
                userActivityOccurred()
                
                if let content = delta.content {
                    collectedContent += content
                    if let lastIndex = messages.indices.last {
                        messages[lastIndex].content = collectedContent
                        messages[lastIndex].isStreaming = true
                    }
                }
                
                if let toolCalls = delta.toolCalls {
                    for tc in toolCalls {
                        if let existing = streamingToolCalls[tc.index] {
                            // Merge: replace with accumulated state from LLMService
                            streamingToolCalls[tc.index] = ToolCall(
                                id: tc.id.isEmpty ? existing.id : tc.id,
                                name: tc.name.isEmpty ? existing.name : tc.name,
                                arguments: tc.arguments
                            )
                        } else {
                            streamingToolCalls[tc.index] = ToolCall(
                                id: tc.id,
                                name: tc.name,
                                arguments: tc.arguments
                            )
                        }
                    }
                    
                    // Update the assistant message with current tool calls
                    let currentToolCalls = Array(streamingToolCalls.values)
                    if let lastIndex = messages.indices.last {
                        messages[lastIndex].toolCalls = currentToolCalls
                        messages[lastIndex].isStreaming = true
                    }
                }
            }
            
            if let lastIndex = messages.indices.last {
                messages[lastIndex].isStreaming = false
            }
            
            // Handle tool calls
            let finalToolCalls = Array(streamingToolCalls.values)
            if !finalToolCalls.isEmpty {
                logger.info("LLM requested \(finalToolCalls.count) tool call(s)")
                if let lastIndex = messages.indices.last {
                    messages[lastIndex].toolCalls = finalToolCalls
                }
                await executeToolCalls(finalToolCalls)
                return
            }
            
            // Speak the response
            if !collectedContent.isEmpty {
                logger.info("LLM response complete, speaking: \(collectedContent.prefix(100))...")
                await speak(collectedContent)
            } else {
                logger.info("LLM response was empty")
                assistantState = .idle
            }
            
        } catch {
            logger.error("LLM stream failed: \(error.localizedDescription)")
            showError(title: "LLM Error", message: error.localizedDescription)
            if let lastIndex = messages.indices.last, messages[lastIndex].role == .assistant {
                messages[lastIndex].isStreaming = false
            }
            assistantState = .idle
        }
    }
    
    // MARK: - Tool Execution
    
    func executeToolCalls(_ toolCalls: [ToolCall]) async {
        guard !toolCalls.isEmpty else { return }
        
        for toolCall in toolCalls {
            userActivityOccurred()
            
            // Set initial pending status
            toolExecutionStatus[toolCall.id] = .pending
            
            // Check if confirmation is needed
            if toolExecutor.requiresConfirmation(toolCall: toolCall) {
                pendingToolConfirmation = ToolConfirmationRequest(
                    toolCall: toolCall,
                    onConfirm: { [weak self] in
                        Task { @MainActor in
                            self?.pendingToolConfirmation = nil
                            await self?.executeSingleTool(toolCall)
                        }
                    },
                    onCancel: { [weak self] in
                        Task { @MainActor in
                            self?.pendingToolConfirmation = nil
                            self?.toolExecutionStatus[toolCall.id] = .failed("User cancelled the tool execution.")
                            let result = ToolResult(toolCallId: toolCall.id, content: "User cancelled the tool execution.")
                            self?.addToolResult(result)
                        }
                    }
                )
                assistantState = .toolExecuting(name: toolCall.name)
                return // Wait for user confirmation
            }
            
            await executeSingleTool(toolCall)
        }
    }
    
    func executeSingleTool(_ toolCall: ToolCall) async {
        assistantState = .toolExecuting(name: toolCall.name)
        userActivityOccurred()
        toolExecutionStatus[toolCall.id] = .running
        
        do {
            let result = try await toolExecutor.execute(toolCall: toolCall)
            toolExecutionStatus[toolCall.id] = .completed(result.content)
            addToolResult(result)
        } catch {
            let errorMessage = error.localizedDescription
            toolExecutionStatus[toolCall.id] = .failed(errorMessage)
            let result = ToolResult(
                toolCallId: toolCall.id,
                content: "Error executing tool: \(errorMessage)"
            )
            addToolResult(result)
        }
    }
    
    func addToolResult(_ result: ToolResult) {
        let toolMessage = ConversationMessage(
            role: .tool,
            content: result.content,
            toolCallId: result.toolCallId
        )
        messages.append(toolMessage)
        
        // Continue the conversation with the tool result
        Task {
            await streamLLMResponse()
        }
    }
    
    // MARK: - TTS
    
    func speak(_ text: String) async {
        assistantState = .speaking
        userActivityOccurred()
        logger.info("Starting speech synthesis")

        do {
            let apiKey = (try? KeychainHelper.read(key: settings.ttsApiKeyIdentifier)) ?? ""
            let audioData = try await ExternalTTSService.synthesize(
                text: text,
                baseURL: settings.ttsBaseURL,
                apiKey: apiKey.isEmpty ? nil : apiKey,
                voice: settings.ttsVoice,
                speed: settings.speechSpeed
            )
            try await audioPlayer.play(data: audioData)
            assistantState = .idle
            resetInactivityTimer()

            // Auto-start listening for multi-turn conversations
            if isPanelVisible && !messages.isEmpty {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await startListening()
            }
        } catch {
            logger.error("Speech synthesis failed: \(error.localizedDescription)")
            showError(title: "Speech Synthesis Error", message: error.localizedDescription)
            assistantState = .idle
        }
    }
    
    func stopSpeaking() {
        audioPlayer.stop()
        assistantState = .idle
    }
    
    func demoVoice() async {
        let demoText = "Hello! This is how I sound."
        logger.info("Playing voice demo")
        isPlayingVoiceDemo = true
        defer { isPlayingVoiceDemo = false }

        do {
            let apiKey = (try? KeychainHelper.read(key: settings.ttsApiKeyIdentifier)) ?? ""
            let audioData = try await ExternalTTSService.synthesize(
                text: demoText,
                baseURL: settings.ttsBaseURL,
                apiKey: apiKey.isEmpty ? nil : apiKey,
                voice: settings.ttsVoice,
                speed: settings.speechSpeed
            )
            try await audioPlayer.play(data: audioData)
        } catch {
            logger.error("Voice demo failed: \(error.localizedDescription)")
            showError(title: "Voice Demo Error", message: error.localizedDescription)
        }
    }
    
    func stopVoiceDemo() {
        audioPlayer.stop()
        isPlayingVoiceDemo = false
    }
    
    // MARK: - Errors
    
    func showError(title: String, message: String) {
        currentError = OracleError(title: title, message: message)
    }
    
    func dismissError() {
        currentError = nil
    }
}

struct ToolConfirmationRequest: Identifiable {
    let id = UUID()
    let toolCall: ToolCall
    let onConfirm: () -> Void
    let onCancel: () -> Void
}

import SwiftUI

struct AssistantPanel: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var inputText = ""
    @State private var showHistory = false
    @State private var panelHovering = false
    @State private var headerFocused = false
    @State private var dockHovering = false
    @State private var dockFocusedMirror = false
    @State private var pillOrbHovering = false
    @State private var pillOrbFocusedMirror = false
    @State private var emptyOrbHovering = false
    @State private var emptyOrbFocusedMirror = false
    @State private var hasCollapsedToPill = false

    @FocusState private var isInputFocused
    @FocusState private var isPanelFocused

    // MARK: - Derived state

    /// Pill phase only after the user has collapsed back to an empty,
    /// idle panel; first open always lands in the full card.
    private var isCardPhase: Bool {
        !(appState.messages.isEmpty
            && appState.currentError == nil
            && appState.pendingToolConfirmation == nil
            && appState.assistantState == .idle
            && hasCollapsedToPill)
    }

    private var cardWidth: CGFloat { isCardPhase ? 600 : 440 }
    private var cardHeight: CGFloat { isCardPhase ? 700 : 120 }
    private var cardRadius: CGFloat { isCardPhase ? OracleRadius.panel : 36 }

    private var shapeAnimation: Animation {
        reduceMotion
            ? OracleMotion.fade
            : Animation.spring(response: 0.45, dampingFraction: 0.85, blendDuration: 0)
    }

    private var stateTint: Color {
        appState.settings.orbTheme.orbPalette.accent(for: appState.assistantState)
    }

    private var horizonOpacity: Double {
        (dockHovering || isInputFocused || dockFocusedMirror) ? 0.4 : 0.22
    }

    private var headerRevealed: Bool {
        panelHovering || headerFocused || showHistory
    }

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var transcribingPreview: String? {
        if case .transcribing(let preview) = appState.assistantState {
            return preview.isEmpty ? nil : preview
        }
        return nil
    }

    private var captionWord: String {
        switch appState.assistantState {
        case .idle: return "Ready"
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking"
        case .transcribing: return "Transcribing"
        case .toolExecuting: return "Running tool"
        }
    }

    /// Static status text, shown only under Reduce Motion.
    private var statusText: String {
        switch appState.assistantState {
        case .idle:
            return "Ready"
        case .listening:
            return "Listening"
        case .transcribing(let preview):
            return preview.isEmpty ? "Transcribing" : preview
        case .thinking:
            return "Thinking"
        case .speaking:
            return "Speaking"
        case .toolExecuting(let name):
            return "Running \(name)…"
        }
    }

    private var orbActionLabel: String {
        switch appState.assistantState {
        case .idle: return "Ready. Start listening"
        case .listening: return "Listening. Stop"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking. Stop"
        case .transcribing: return "Transcribing"
        case .toolExecuting: return "Running a tool"
        }
    }

    private var orbHelpText: String {
        switch appState.assistantState {
        case .idle: return "Start listening"
        case .listening: return "Stop listening"
        case .speaking: return "Stop speaking"
        default: return captionWord
        }
    }

    private var micIcon: String {
        switch appState.assistantState {
        case .listening, .speaking: return "stop.fill"
        default: return "waveform"
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            phaseContent
                .background(OracleGlassBackground(cornerRadius: cardRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    stateTint.opacity(0.6),
                                    Color.white.opacity(0.08),
                                    stateTint.opacity(0.3)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: OracleHairline.width
                        )
                )
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.clear, stateTint.opacity(horizonOpacity)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 110)
                        .allowsHitTesting(false)
                        .animation(OracleMotion.hoverIn, value: horizonOpacity)
                }
                .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 32, x: 0, y: 16)
        }
        .frame(width: cardWidth, height: cardHeight)
        .animation(shapeAnimation, value: isCardPhase)
        .frame(width: 600, height: 700)
        .focusable(true)
        .focused($isPanelFocused)
        .onAppear { isPanelFocused = true }
        .onHover { panelHovering = $0 }
        .onKeyPress(.escape) {
            appState.dismissPanel()
            return .handled
        }
        .onKeyPress(keys: ["k"]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            hasCollapsedToPill = false
            isInputFocused = true
            return .handled
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        if isCardPhase {
            cardPhase
                .transition(.opacity)
        } else {
            pillPhase
                .transition(.opacity)
        }
    }

    // MARK: - Pill phase (pure orb + ghost caption)

    private var pillPhase: some View {
        VStack(spacing: OracleSpacing.s1) {
            OrbButtonView(
                state: appState.assistantState,
                size: 72,
                actionLabel: orbActionLabel,
                helpText: orbHelpText,
                onFocusChange: { pillOrbFocusedMirror = $0 },
                onHoverChange: { pillOrbHovering = $0 },
                action: orbAction
            )
            captionPill(visible: reduceMotion || pillOrbHovering || pillOrbFocusedMirror)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func captionPill(visible: Bool) -> some View {
        Text(captionWord)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, OracleSpacing.s2)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white.opacity(0.06)))
            .overlay(Capsule().stroke(Color.hairline, lineWidth: OracleHairline.width))
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 2)
            .animation(.easeOut(duration: 0.18), value: visible)
            .accessibilityHidden(true)
    }

    // MARK: - Card phase

    private var cardPhase: some View {
        VStack(spacing: 0) {
            headerRow

            if let error = appState.currentError {
                ErrorBanner(error: error) {
                    appState.dismissError()
                }
                .padding(.horizontal, OracleSpacing.s4)
                .padding(.top, OracleSpacing.s2)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if reduceMotion {
                Text(statusText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, OracleSpacing.s2)
                    .accessibilityLabel("Status: \(statusText)")
            }

            if appState.messages.isEmpty {
                emptyState
                    .frame(maxHeight: .infinity)
            } else {
                ConversationView(
                    messages: appState.messages,
                    toolStatus: appState.toolExecutionStatus
                )
                .frame(maxHeight: .infinity)
            }

            if let confirmation = appState.pendingToolConfirmation {
                ToolConfirmationView(request: confirmation)
                    .padding(.horizontal, OracleSpacing.s4)
                    .padding(.bottom, OracleSpacing.s2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let preview = transcribingPreview {
                Text(preview)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, OracleSpacing.s4)
                    .padding(.bottom, OracleSpacing.s1)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .bottom)))
            }

            hintRow
            dockBar
        }
    }

    private var headerRow: some View {
        HStack(spacing: OracleSpacing.s2) {
            Text("Oracle")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            HStack(spacing: 2) {
                PanelHeaderButton(
                    systemName: "clock.arrow.circlepath",
                    helpText: "Past conversations",
                    onFocusChange: { headerFocused = $0 },
                    action: { showHistory.toggle() }
                )
                .popover(isPresented: $showHistory) {
                    HistoryPopoverView(
                        showHistory: $showHistory,
                        onNewConversation: { hasCollapsedToPill = true }
                    )
                }

                PanelHeaderButton(
                    systemName: "square.and.pencil",
                    helpText: "New conversation",
                    onFocusChange: { headerFocused = $0 },
                    action: {
                        appState.newConversation()
                        hasCollapsedToPill = true
                    }
                )

                PanelHeaderButton(
                    systemName: "gearshape",
                    helpText: "Settings",
                    onFocusChange: { headerFocused = $0 },
                    action: { appState.onOpenSettings?() }
                )

                PanelHeaderButton(
                    systemName: "xmark",
                    helpText: "Close panel",
                    onFocusChange: { headerFocused = $0 },
                    action: { appState.dismissPanel() }
                )
            }
            .opacity(headerRevealed ? 1 : 0)
            .offset(y: headerRevealed ? 0 : 2)
            .animation(.easeOut(duration: 0.18), value: headerRevealed)
        }
        .padding(.horizontal, OracleSpacing.s4)
        .padding(.top, OracleSpacing.s3)
    }

    // MARK: - Empty state (card phase only)

    private var emptyState: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: OracleSpacing.s4) {
                VStack(spacing: OracleSpacing.s1) {
                    OrbButtonView(
                        state: appState.assistantState,
                        size: 132,
                        actionLabel: orbActionLabel,
                        helpText: orbHelpText,
                        onFocusChange: { emptyOrbFocusedMirror = $0 },
                        onHoverChange: { emptyOrbHovering = $0 },
                        action: orbAction
                    )
                    captionPill(visible: reduceMotion || emptyOrbHovering || emptyOrbFocusedMirror)
                }

                VStack(spacing: OracleSpacing.s1) {
                    Text(greeting)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("What should Oracle do?")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: OracleSpacing.s3),
                        GridItem(.flexible(), spacing: OracleSpacing.s3)
                    ],
                    spacing: OracleSpacing.s3
                ) {
                    SuggestionTile(
                        systemName: "cloud.sun.fill",
                        label: "Weather in Tokyo",
                        prompt: "What's the weather in Tokyo?",
                        tint: .warning
                    ) { sendPrompt("What's the weather in Tokyo?") }

                    SuggestionTile(
                        systemName: "clock.fill",
                        label: "Time in London",
                        prompt: "What time is it in London?",
                        tint: .oracleTeal
                    ) { sendPrompt("What time is it in London?") }

                    SuggestionTile(
                        systemName: "app.badge.fill",
                        label: "Open Calculator",
                        prompt: "Open Calculator",
                        tint: .oracleTeal
                    ) { sendPrompt("Open Calculator") }

                    SuggestionTile(
                        systemName: "doc.on.clipboard",
                        label: "Read clipboard",
                        prompt: "What's on my clipboard?",
                        tint: .oracleTeal
                    ) { sendPrompt("What's on my clipboard?") }
                }

                VStack(alignment: .leading) {
                    SetupChecklistView(compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(OracleSpacing.s3 + 2)
                .oracleGlass(cornerRadius: OracleRadius.card)
            }
            .padding(OracleSpacing.s4)
        }
    }

    // MARK: - Dock (fused to the panel bottom edge)

    private var hintRow: some View {
        HStack(spacing: OracleSpacing.s1) {
            Image(systemName: "keyboard")
                .font(.system(size: 10))
            Text("⌘⇧Space to talk · Type to write instead")
                .font(.system(size: 11))
        }
        .foregroundStyle(Color.secondary.opacity(0.65))
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, OracleSpacing.s1)
        .padding(.bottom, OracleSpacing.s1)
        .accessibilityHidden(true)
    }

    private var dockBar: some View {
        HStack(spacing: OracleSpacing.s3) {
            OrbButtonView(
                state: appState.assistantState,
                size: 38,
                micIcon: micIcon,
                actionLabel: orbActionLabel,
                helpText: orbHelpText,
                onFocusChange: { dockFocusedMirror = $0 },
                onHoverChange: { dockHovering = $0 },
                action: orbAction
            )

            TextField("Type a message…", text: $inputText)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($isInputFocused)
                .onSubmit { sendInput() }
                .accessibilityLabel("Type a message")

            Button(action: sendInput) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(trimmedInput.isEmpty ? Color.secondary.opacity(0.35) : Color.ember)
            }
            .buttonStyle(PanelHeaderButtonStyle())
            .disabled(trimmedInput.isEmpty)
            .help("Send message")
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal, OracleSpacing.s4)
        .padding(.vertical, OracleSpacing.s2 + 2)
        .background(Rectangle().fill(Color.white.opacity(0.04)))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: OracleHairline.width)
        }
        .onHover { dockHovering = $0 }
    }

    // MARK: - Actions

    private func orbAction() {
        switch appState.assistantState {
        case .idle:
            Task { await appState.startListening() }
        case .listening:
            Task { await appState.finishListening() }
        case .speaking:
            appState.stopSpeaking()
        default:
            break
        }
    }

    private func sendInput() {
        let text = trimmedInput
        guard !text.isEmpty else { return }
        inputText = ""
        Task { await appState.sendTextMessage(text) }
    }

    private func sendPrompt(_ prompt: String) {
        Task { await appState.sendTextMessage(prompt) }
    }
}

// MARK: - Orb as a real Button

private struct OrbButtonView: View {
    let state: AssistantState
    var size: CGFloat = 110
    var micIcon: String? = nil
    let actionLabel: String
    let helpText: String
    var onFocusChange: ((Bool) -> Void)? = nil
    var onHoverChange: ((Bool) -> Void)? = nil
    let action: () -> Void

    @State private var isHovering = false
    @FocusState private var isFocused

    var body: some View {
        Button(action: action) {
            ZStack {
                OrbView(state: state, size: size, rimIsBright: isHovering || isFocused)
                if let micIcon {
                    Image(systemName: micIcon)
                        .font(.system(size: size * 0.3, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(PanelHeaderButtonStyle())
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in onFocusChange?(focused) }
        .onHover { hovering in
            isHovering = hovering
            onHoverChange?(hovering)
        }
        .help(helpText)
        .accessibilityLabel(actionLabel)
    }
}

// MARK: - Suggestion tile

private struct SuggestionTile: View {
    let systemName: String
    let label: String
    let prompt: String
    let tint: Color
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: OracleSpacing.s2) {
                Image(systemName: systemName)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, OracleSpacing.s3 + 2)
            .background(
                RoundedRectangle(cornerRadius: OracleRadius.card, style: .continuous)
                    .fill(Color.glassFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OracleRadius.card, style: .continuous)
                    .stroke(
                        isHovering ? tint.opacity(0.45) : Color.hairline,
                        lineWidth: OracleHairline.width
                    )
                    .animation(OracleMotion.hoverIn, value: isHovering)
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovering ? 1.02 : 1.0)
        .animation(OracleMotion.hoverIn, value: isHovering)
        .onHover { hovering in
            withAnimation(OracleMotion.hoverIn) { isHovering = hovering }
        }
        .help(prompt)
        .accessibilityLabel(prompt)
    }
}

// MARK: - History popover

private struct HistoryPopoverView: View {
    @Environment(AppState.self) private var appState
    @Binding var showHistory: Bool
    var onNewConversation: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: OracleSpacing.s3) {
            Text("Past conversations")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            if appState.savedSessions.isEmpty {
                Text("No saved conversations")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, OracleSpacing.s2)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(appState.savedSessions) { session in
                            HistoryRow(
                                session: session,
                                onSelect: {
                                    appState.loadSession(session)
                                    showHistory = false
                                },
                                onDelete: {
                                    appState.deleteSession(session)
                                }
                            )
                        }
                    }
                }
                .frame(maxHeight: 320)
            }

            HStack {
                Button("New conversation") {
                    appState.newConversation()
                    onNewConversation?()
                    showHistory = false
                }
                .buttonStyle(GlassButtonStyle(tint: .ember, isProminent: true))
                .help("Start a new conversation")
                .accessibilityLabel("New conversation")
                Spacer()
            }
        }
        .padding(OracleSpacing.s4)
        .frame(width: 320)
    }
}

private struct HistoryRow: View {
    let session: ChatSession
    let onSelect: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: OracleSpacing.s2) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title.isEmpty ? "Untitled conversation" : session.title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(session.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.title.isEmpty ? "Untitled conversation" : session.title)

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isHovering ? Color.danger : Color.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Delete conversation")
            .accessibilityLabel("Delete conversation")
        }
        .padding(.horizontal, OracleSpacing.s2)
        .padding(.vertical, OracleSpacing.s2)
        .background(
            RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                .fill(isHovering ? Color.white.opacity(0.06) : Color.clear)
        )
        .animation(OracleMotion.hoverIn, value: isHovering)
        .onHover { hovering in
            withAnimation(OracleMotion.hoverIn) { isHovering = hovering }
        }
    }
}

// MARK: - Error chip (1-line toast, expands on hover/focus/tap)

struct ErrorBanner: View {
    let error: OracleError
    let dismiss: () -> Void

    @State private var isExpanded = false
    @State private var isHovering = false
    @FocusState private var isChipFocused
    @FocusState private var isDismissFocused

    private var revealed: Bool {
        isExpanded || isHovering || isChipFocused || isDismissFocused
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OracleSpacing.s1) {
            HStack(spacing: OracleSpacing.s2) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.danger)
                    .accessibilityHidden(true)

                Text(error.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: OracleSpacing.s2)

                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focused($isDismissFocused)
                .opacity(revealed ? 1 : 0)
                .animation(.easeOut(duration: 0.18), value: revealed)
                .help("Dismiss error")
                .accessibilityLabel("Dismiss error")
            }

            if revealed {
                Text(error.message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, OracleSpacing.s3)
        .padding(.vertical, OracleSpacing.s2)
        .background(
            RoundedRectangle(cornerRadius: OracleRadius.chip, style: .continuous)
                .fill(Color.danger.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: OracleRadius.chip, style: .continuous)
                .stroke(Color.danger.opacity(0.35), lineWidth: OracleHairline.width)
        )
        .contentShape(RoundedRectangle(cornerRadius: OracleRadius.chip, style: .continuous))
        .focusable(true)
        .focused($isChipFocused)
        .onTapGesture {
            withAnimation(OracleMotion.hoverIn) { isExpanded.toggle() }
        }
        .onHover { hovering in
            withAnimation(OracleMotion.hoverIn) { isHovering = hovering }
        }
        .animation(.easeOut(duration: 0.18), value: revealed)
        .help(error.message)
        .accessibilityLabel("\(error.title). \(error.message)")
        .accessibilityHint("Tap to show or hide the full message")
    }
}

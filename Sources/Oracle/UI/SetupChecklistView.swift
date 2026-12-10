import SwiftUI
import AppKit

/// First-run checklist: five icon rows, one line each. The non-compact form adds a
/// progress ring and a recheck button; compact (panel empty state) is rows only.
struct SetupChecklistView: View {
    let compact: Bool

    init(compact: Bool = false) {
        self.compact = compact
    }

    @Environment(AppState.self) private var appState
    @State private var micGranted: Bool?
    @State private var accessibilityGranted = false
    @State private var isChecking = false

    private enum Status {
        case ok, warning, info, pending
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 10) {
            if compact {
                compactHeader
            } else {
                header
            }
            rows
            if !compact {
                Text("Change any of this later in Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { Task { await refresh() } }
        .onChange(of: appState.settings.providers.count) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.models.count) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.selectedModelId) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.sttMode) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.sttProviderId) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.ttsBaseURL) { _, _ in Task { await refresh() } }
        .onChange(of: appState.settings.ttsVoice) { _, _ in Task { await refresh() } }
    }

    // MARK: - Header (non-compact)

    private var header: some View {
        HStack(spacing: 12) {
            progressRing
            VStack(alignment: .leading, spacing: 1) {
                Text("Finish setup")
                    .font(.headline)
                Text("\(completedCount) of 4 ready")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await refresh() }
            } label: {
                if isChecking {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .buttonStyle(.borderless)
            .help("Recheck")
            .accessibilityLabel("Recheck")
        }
    }

    /// Compact header: mini readiness ring with the next step's glyph in the centre.
    private var compactHeader: some View {
        let fraction = Double(completedCount) / 4.0
        return HStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: nextStepSymbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 28, height: 28)
            Text("\(completedCount) of 4 ready")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .accessibilityLabel("\(completedCount) of 4 checks ready")
    }

    private var nextStepSymbol: String {
        if micStatus != .ok { return "mic.fill" }
        if speechStatus != .ok { return "waveform" }
        if modelStatus != .ok { return "cpu.fill" }
        if !accessibilityGranted { return "keyboard" }
        return "checkmark"
    }

    private var progressRing: some View {
        let fraction = Double(completedCount) / 4.0
        return ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(completedCount)/4")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .frame(width: 42, height: 42)
        .accessibilityLabel("\(completedCount) of 4 checks ready")
    }

    // MARK: - Rows

    private var rows: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            row(
                title: "Microphone",
                detail: micDetail,
                status: micStatus,
                actionTitle: micGranted == false ? "Open System Settings" : nil,
                action: { openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") }
            )
            row(
                title: "Speech recognition",
                detail: speechDetail,
                status: speechStatus,
                actionTitle: speechStatus == .warning ? "Open Settings" : nil,
                action: { appState.onOpenSettings?() }
            )
            row(
                title: "AI model",
                detail: modelDetail,
                status: modelStatus,
                actionTitle: modelStatus == .warning ? "Open Settings" : nil,
                action: { appState.onOpenSettings?() }
            )
            row(
                title: "Voice",
                detail: voiceDetail,
                status: .info,
                actionTitle: appState.isPlayingVoiceDemo ? "Stop" : "Test voice",
                action: {
                    if appState.isPlayingVoiceDemo {
                        appState.stopVoiceDemo()
                    } else {
                        Task { await appState.demoVoice() }
                    }
                }
            )
            row(
                title: "Accessibility",
                detail: accessibilityGranted ? "Global hotkey ready" : "Needed for the global hotkey",
                status: accessibilityGranted ? .ok : .warning,
                actionTitle: accessibilityGranted ? nil : "Open System Settings",
                action: { openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") }
            )
        }
    }

    @ViewBuilder
    private func row(
        title: String,
        detail: String,
        status: Status,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: compact ? 8 : 10) {
            statusIcon(status)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(compact ? .system(size: 12, weight: .medium) : .system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text(detail)
                    .font(compact ? .caption2 : .caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            // Fix actions only appear on rows that need attention (and never in compact).
            if !compact, let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .help(actionTitle)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func statusIcon(_ status: Status) -> some View {
        let name: String
        let color: Color
        switch status {
        case .ok: name = "checkmark.circle.fill"; color = .green
        case .warning: name = "exclamationmark.triangle.fill"; color = .orange
        case .info: name = "info.circle.fill"; color = .secondary
        case .pending: name = "circle"; color = .secondary
        }
        return Image(systemName: name)
            .font(.system(size: compact ? 14 : 16))
            .foregroundStyle(color)
            .frame(width: compact ? 16 : 20)
    }

    // MARK: - Checks

    private func refresh() async {
        isChecking = true
        micGranted = await AudioRecorder.checkPermission()
        accessibilityGranted = AXIsProcessTrustedWithOptions(
            ["AXTrustedCheckOptionPrompt": false] as CFDictionary
        )
        isChecking = false
    }

    private var micStatus: Status {
        switch micGranted {
        case true: return .ok
        case false: return .warning
        case nil: return .pending
        }
    }

    private var micDetail: String {
        switch micGranted {
        case true: return "Allowed"
        case false: return "Not granted"
        case nil: return "Checking…"
        }
    }

    private var speechStatus: Status {
        switch appState.settings.sttMode {
        case .macOSDefault: return .ok
        case .api: return appState.settings.sttProvider != nil ? .ok : .warning
        }
    }

    private var speechDetail: String {
        switch appState.settings.sttMode {
        case .macOSDefault:
            return "On-device macOS recognition"
        case .api:
            if let provider = appState.settings.sttProvider {
                return "\(provider.name) · \(appState.settings.sttModel)"
            }
            return "No provider chosen"
        }
    }

    private var modelStatus: Status {
        guard appState.settings.selectedModel != nil,
              let provider = appState.settings.selectedProvider else {
            return .warning
        }
        let isLocal = provider.baseURL.contains("localhost") || provider.baseURL.contains("127.0.0.1")
        if provider.apiKey.isEmpty && !isLocal {
            return .warning
        }
        return .ok
    }

    private var modelDetail: String {
        guard let model = appState.settings.selectedModel,
              let provider = appState.settings.selectedProvider else {
            return "No model selected"
        }
        let isLocal = provider.baseURL.contains("localhost") || provider.baseURL.contains("127.0.0.1")
        if provider.apiKey.isEmpty && !isLocal {
            return "\(model.displayName) via \(provider.name) — no key saved"
        }
        return "\(model.displayName) via \(provider.name)"
    }

    private var voiceDetail: String {
        let host = URL(string: appState.settings.ttsBaseURL)?.host ?? appState.settings.ttsBaseURL
        return "\(appState.settings.ttsVoice) · \(host)"
    }

    private var completedCount: Int {
        [micStatus, speechStatus, modelStatus, accessibilityGranted ? Status.ok : Status.warning]
            .filter { $0 == .ok }
            .count
    }

    private func openSettings(_ urlString: String) {
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}

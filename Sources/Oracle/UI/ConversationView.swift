import SwiftUI
import AppKit

struct ConversationView: View {
    let messages: [ConversationMessage]
    let toolStatus: [String: ToolExecutionStatus]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Hide raw tool result messages; results show inline in ToolCallView.
    private var visibleMessages: [ConversationMessage] {
        messages.filter { $0.role != .tool }
    }

    private var lastSignature: String {
        guard let last = visibleMessages.last else { return "" }
        return "\(last.id.uuidString)|\(last.content.count)|\(last.toolCalls?.count ?? 0)|\(last.isStreaming)"
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: OracleSpacing.s3) {
                    ForEach(visibleMessages) { message in
                        MessageBubble(message: message, toolStatus: toolStatus)
                            .id(message.id)
                            .transition(
                                .scale(scale: 0.96, anchor: .bottom)
                                    .combined(with: .opacity)
                            )
                    }
                }
                .padding(.horizontal, OracleSpacing.s4)
                .padding(.vertical, OracleSpacing.s3)
                .animation(reduceMotion ? nil : OracleMotion.fade, value: messages.count)
            }
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [.clear, .white],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 24)
                    Rectangle().fill(Color.white)
                    LinearGradient(
                        colors: [.white, .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 24)
                }
            )
            .onAppear {
                scrollToLast(proxy, animated: false)
            }
            .onChange(of: messages.count) { _, _ in
                scrollToLast(proxy, animated: true)
            }
            .onChange(of: lastSignature) { _, _ in
                scrollToLast(proxy, animated: true)
            }
        }
    }

    private func scrollToLast(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let last = visibleMessages.last else { return }
        if animated && !reduceMotion {
            withAnimation(OracleMotion.fade) {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

struct MessageBubble: View {
    let message: ConversationMessage
    let toolStatus: [String: ToolExecutionStatus]

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isHovering = false
    @FocusState private var focusedAction: ActionKind?

    private enum ActionKind {
        case copy, speak
    }

    private var isUser: Bool {
        message.role == .user
    }

    private var actionsRevealed: Bool {
        isHovering || focusedAction != nil
    }

    private var themeAccent: Color {
        appState.settings.orbTheme.orbPalette.idle.count > 4
            ? appState.settings.orbTheme.orbPalette.idle[4]
            : .ember
    }

    var body: some View {
        Group {
            if isUser {
                HStack {
                    Spacer(minLength: 56)
                    userPill
                }
            } else {
                assistantColumn
            }
        }
        .overlay(alignment: .topTrailing) {
            actionsPill
                .offset(y: actionsRevealed ? -8 : -6)
        }
        .onHover { hovering in
            withAnimation(OracleMotion.hoverIn) { isHovering = hovering }
        }
        .contextMenu {
            Button("Copy message") { copyMessage() }
            if message.role == .assistant {
                Button("Read aloud") { speakMessage() }
            }
        }
    }

    // MARK: - User: faint tinted pill, no stroke

    private var userPill: some View {
        Text(message.content)
            .font(.system(size: 15))
            .foregroundStyle(.primary)
            .lineSpacing(2)
            .padding(.horizontal, OracleSpacing.s3 + 2)
            .padding(.vertical, OracleSpacing.s2 + 2)
            .background(
                RoundedRectangle(cornerRadius: OracleRadius.bubble, style: .continuous)
                    .fill(themeAccent.opacity(0.14))
            )
            .accessibilityLabel("You said: \(message.content)")
    }

    // MARK: - Assistant: bare text with a 2pt leading gradient rule

    private var assistantColumn: some View {
        HStack(alignment: .top, spacing: OracleSpacing.s3) {
            RoundedRectangle(cornerRadius: 1, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.4), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 2)
                .frame(maxHeight: .infinity)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: OracleSpacing.s2) {
                if let toolCalls = message.toolCalls, !toolCalls.isEmpty {
                    ForEach(toolCalls, id: \.id) { tc in
                        ToolCallView(
                            toolCall: tc,
                            status: toolStatus[tc.id]
                        )
                    }
                }

                if !message.content.isEmpty || message.isStreaming {
                    HStack(alignment: .bottom, spacing: 3) {
                        assistantText
                        if message.isStreaming {
                            StreamingCaret()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: OracleSpacing.s5)
        }
    }

    @ViewBuilder
    private var assistantText: some View {
        if let attributed = try? AttributedString(
            markdown: message.content,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        ), !message.content.isEmpty {
            Text(attributed)
                .font(.system(size: 15))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .textSelection(.enabled)
        } else if !message.content.isEmpty {
            Text(message.content)
                .font(.system(size: 15))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .textSelection(.enabled)
        }
    }

    // MARK: - Hover/focus-reveal actions (top-right, reserved overlay)

    private var actionsPill: some View {
        HStack(spacing: OracleSpacing.s1) {
            Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 10))
                .foregroundStyle(Color.secondary)
                .accessibilityLabel("Sent at \(message.timestamp.formatted(date: .omitted, time: .shortened))")

            Button(action: copyMessage) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .focused($focusedAction, equals: .copy)
            .help("Copy message")
            .accessibilityLabel("Copy message")

            if message.role == .assistant {
                Button(action: speakMessage) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .focused($focusedAction, equals: .speak)
                .help("Read aloud")
                .accessibilityLabel("Read aloud")
            }
        }
        .padding(.horizontal, OracleSpacing.s2)
        .padding(.vertical, OracleSpacing.s1)
        .background(
            RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                .fill(Color.oracleInk.opacity(0.8))
        )
        .overlay(
            RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                .stroke(Color.hairline, lineWidth: OracleHairline.width)
        )
        .opacity(actionsRevealed ? 1 : 0)
        .animation(.easeOut(duration: 0.18), value: actionsRevealed)
        .accessibilityElement(children: .contain)
    }

    private func copyMessage() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(message.content, forType: .string)
    }

    private func speakMessage() {
        guard message.role == .assistant, !message.content.isEmpty else { return }
        Task { await appState.speakMessage(message.content) }
    }
}

private struct StreamingCaret: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBright = false

    var body: some View {
        Rectangle()
            .fill(Color.ember)
            .frame(width: 2, height: 13)
            .opacity(reduceMotion ? 0.8 : (isBright ? 1.0 : 0.25))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                    isBright = true
                }
            }
            .accessibilityHidden(true)
    }
}

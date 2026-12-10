import SwiftUI

/// Safety drawer: rises from the dock with an amber rim. The glyph, the
/// tool name and a one-line truncated command are always visible — never
/// hover-only. Cancel takes the default keyboard focus so Return can
/// never run the command.
struct ToolConfirmationView: View {
    let request: ToolConfirmationRequest

    @State private var showFull = false
    @FocusState private var isCancelFocused

    private var info: (icon: String, color: Color, label: String) {
        ToolGlyph.info(for: request.toolCall.name)
    }

    private var commandPreview: String {
        if let data = request.toolCall.arguments.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for key in ["command", "script", "query"] {
                if let value = json[key] as? String, !value.isEmpty {
                    return value.components(separatedBy: .newlines).first ?? value
                }
            }
        }
        return request.toolCall.arguments.components(separatedBy: .newlines).first
            ?? request.toolCall.arguments
    }

    private var formattedArguments: String {
        guard let data = request.toolCall.arguments.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data),
              let prettyData = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted) else {
            return request.toolCall.arguments
        }
        return String(data: prettyData, encoding: .utf8) ?? request.toolCall.arguments
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OracleSpacing.s3) {
            HStack(alignment: .top, spacing: OracleSpacing.s3) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.warning)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Run this command?")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(info.label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(commandPreview)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Color.secondary.opacity(0.9))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: OracleSpacing.s2)
            }

            Text("Oracle will run this on your Mac. Check the command before you continue.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            if showFull {
                ScrollView {
                    Text(formattedArguments)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Color.secondary.opacity(0.9))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(OracleSpacing.s3)
                }
                .frame(maxHeight: 110)
                .background(Color.black.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                        .stroke(Color.hairline, lineWidth: OracleHairline.width)
                )
                .transition(.opacity.combined(with: .scale(scale: 0.99, anchor: .top)))
            }

            HStack(spacing: OracleSpacing.s3) {
                Button(showFull ? "Hide full command" : "Show full command") {
                    withAnimation(OracleMotion.hoverIn) { showFull.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .help(showFull ? "Hide the full command" : "Show the full command")
                .accessibilityLabel(showFull ? "Hide full command" : "Show full command")

                Spacer()

                Button("Cancel") {
                    request.onCancel()
                }
                .buttonStyle(GlassButtonStyle(tint: .secondary))
                .focused($isCancelFocused)
                .keyboardShortcut(.cancelAction)
                .help("Cancel, Escape")
                .accessibilityLabel("Cancel. Shortcut: Escape")

                Button("Run command") {
                    request.onConfirm()
                }
                .buttonStyle(GlassButtonStyle(tint: .ember, isProminent: true))
                .help("Run this command")
                .accessibilityLabel("Run command")
            }
        }
        .padding(OracleSpacing.s4)
        .background(
            RoundedRectangle(cornerRadius: OracleRadius.confirmation, style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: OracleRadius.confirmation, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.warning.opacity(0.55), Color.warning.opacity(0.25)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: OracleHairline.width
                )
        )
        .shadow(color: .black.opacity(0.25), radius: 20, x: 0, y: 10)
        .onAppear { isCancelFocused = true }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Run this command? \(info.label). \(commandPreview)")
    }
}

struct GlassButtonStyle: ButtonStyle {
    var tint: Color
    var isProminent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        GlassButtonLabel(
            label: configuration.label,
            isPressed: configuration.isPressed,
            tint: tint,
            isProminent: isProminent
        )
    }
}

private struct GlassButtonLabel<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let tint: Color
    let isProminent: Bool

    @State private var isHovering = false

    var body: some View {
        label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isProminent ? Color.white : Color.primary)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                    .fill(
                        isProminent
                            ? tint.opacity(isPressed ? 0.75 : (isHovering ? 1.0 : 0.92))
                            : Color.white.opacity(isPressed ? 0.10 : (isHovering ? 0.10 : 0.06))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: OracleRadius.control, style: .continuous)
                    .stroke(
                        isProminent ? tint.opacity(0.5) : Color.hairlineStrong,
                        lineWidth: OracleHairline.width
                    )
            )
            .scaleEffect(isPressed ? 0.985 : 1.0)
            .offset(y: isPressed ? 1 : 0)
            .animation(OracleMotion.press, value: isPressed)
            .animation(OracleMotion.hoverIn, value: isHovering)
            .onHover { hovering in
                withAnimation(OracleMotion.hoverIn) { isHovering = hovering }
            }
    }
}

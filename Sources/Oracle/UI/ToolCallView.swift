import SwiftUI

/// The one glyph table for every tool: domain hue as glyph colour plus a
/// ~15% tile tint only. Read/write and get/set pairs differ by shape.
/// Never violet/indigo/purple/pink.
enum ToolGlyph {
    static func info(for name: String) -> (icon: String, color: Color, label: String) {
        switch name {
        case "execute_shell":
            return ("terminal.fill", .oracleSlate, "Terminal")
        case "run_applescript":
            return ("applescript.fill", .ember, "AppleScript")
        case "web_search":
            return ("magnifyingglass", .oracleTeal, "Web Search")
        case "fetch_url":
            return ("arrow.down.circle.fill", .toolSky, "Fetch URL")
        case "list_directory":
            return ("folder.fill", .toolSky, "List Directory")
        case "read_file":
            return ("doc.text.fill", .toolSky, "Read File")
        case "write_file":
            return ("doc.badge.plus", .warning, "Write File")
        case "system_info":
            return ("cpu.fill", .oracleSlate, "System Info")
        case "get_datetime":
            return ("clock.fill", .oracleTeal, "Date & Time")
        case "get_weather":
            return ("cloud.sun.fill", .warning, "Weather")
        case "open_application":
            return ("app.badge.fill", .oracleTeal, "Open App")
        case "get_clipboard":
            return ("doc.on.clipboard", .oracleTeal, "Read Clipboard")
        case "set_clipboard":
            return ("doc.on.doc.fill", .oracleTeal, "Copy to Clipboard")
        default:
            return ("hammer.fill", .secondary, name)
        }
    }
}

struct ToolCallView: View {
    let toolCall: ToolCall
    let status: ToolExecutionStatus?

    @State private var isExpanded = false
    @State private var isHovering = false
    @FocusState private var isPillFocused

    private var info: (icon: String, color: Color, label: String) {
        ToolGlyph.info(for: toolCall.name)
    }

    private var statusWord: String {
        switch status {
        case .pending: return "Waiting for confirmation"
        case .running: return "Running"
        case .completed: return "Done"
        case .failed: return "Failed"
        case .none: return "Not started"
        }
    }

    private var formattedArguments: String {
        guard let data = toolCall.arguments.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data),
              let prettyData = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted) else {
            return toolCall.arguments
        }
        return String(data: prettyData, encoding: .utf8) ?? toolCall.arguments
    }

    private func firstLine(of text: String) -> String {
        text.components(separatedBy: .newlines).first ?? text
    }

    /// One-line pill preview: the failed reason when failed, the first
    /// result line when done, otherwise the arguments (live while running).
    private var previewText: String {
        switch status {
        case .failed(let result):
            return firstLine(of: result)
        case .completed(let result):
            return firstLine(of: result)
        default:
            return firstLine(of: formattedArguments)
        }
    }

    private var chevronRevealed: Bool {
        isHovering || isExpanded || isPillFocused
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(OracleMotion.panel) { isExpanded.toggle() }
            } label: {
                pillRow
            }
            .buttonStyle(.plain)
            .focused($isPillFocused)

            if isExpanded {
                drawer
            }
        }
        .background(
            RoundedRectangle(cornerRadius: OracleRadius.card, style: .continuous)
                .fill(Color.glassFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OracleRadius.card, style: .continuous)
                .stroke(
                    isHovering || isPillFocused || isExpanded
                        ? info.color.opacity(0.45)
                        : Color.hairline,
                    lineWidth: OracleHairline.width
                )
                .animation(OracleMotion.hoverIn, value: isHovering || isPillFocused)
        )
        .animation(OracleMotion.panel, value: isExpanded)
        .onHover { hovering in withAnimation(OracleMotion.hoverIn) { isHovering = hovering } }
        .contextMenu {
            Button(isExpanded ? "Hide details" : "Show details") {
                withAnimation(OracleMotion.panel) { isExpanded.toggle() }
            }
        }
        .help("Status: \(statusWord)")
        .accessibilityLabel("\(info.label). Status: \(statusWord)")
    }

    private var pillRow: some View {
        HStack(spacing: OracleSpacing.s2 + 2) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(info.color.opacity(0.15))
                .frame(width: 28, height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            isHovering ? info.color.opacity(0.45) : Color.white.opacity(0.08),
                            lineWidth: OracleHairline.width
                        )
                )
                .overlay(
                    Image(systemName: info.icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(info.color)
                )
                .accessibilityHidden(true)

            StatusBadge(status: status, tint: info.color)
                .accessibilityHidden(true)

            Text(previewText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color.secondary.opacity(0.9))
                .lineLimit(2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Reserved space: fades in on hover/focus, never shifts layout.
            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.secondary)
                .frame(width: 16, height: 16)
                .opacity(chevronRevealed ? 1 : 0)
                .offset(y: chevronRevealed ? 0 : 2)
                .animation(.easeOut(duration: 0.18), value: chevronRevealed)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, OracleSpacing.s3)
        .padding(.vertical, OracleSpacing.s1)
        .frame(minHeight: 36)
        .contentShape(Rectangle())
    }

    private var drawer: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: OracleHairline.width)

            Text(formattedArguments)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color.secondary.opacity(0.9))
                .textSelection(.enabled)
                .padding(OracleSpacing.s3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.18))

            if let status {
                switch status {
                case .completed(let result):
                    resultBlock(result: result, tint: .success)
                case .failed(let result):
                    resultBlock(result: result, tint: .danger)
                case .pending, .running:
                    EmptyView()
                }
            }
        }
    }

    private func resultBlock(result: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: OracleHairline.width)
            Text(result)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color.secondary.opacity(0.9))
                .textSelection(.enabled)
                .padding(OracleSpacing.s3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(tint.opacity(0.05))
    }
}

/// Status as shape + colour only. The word lives in the tooltip and the
/// accessibility label, never as text on the card.
struct StatusBadge: View {
    let status: ToolExecutionStatus?
    var tint: Color = .ember

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false
    @State private var rotation: Double = 0

    var body: some View {
        Group {
            switch status {
            case .pending:
                Circle()
                    .fill(Color.warning.opacity(isPulsing ? 0.45 : 1.0))
                    .frame(width: 7, height: 7)
                    .padding(4.5)
                    .background(Circle().fill(Color.oracleInk.opacity(0.85)))
                    .overlay(Circle().stroke(Color.hairline, lineWidth: OracleHairline.width))
            case .running:
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 10, height: 10)
                    .rotationEffect(.degrees(rotation))
                    .padding(3)
                    .background(Circle().fill(Color.oracleInk.opacity(0.85)))
                    .overlay(Circle().stroke(Color.hairline, lineWidth: OracleHairline.width))
            case .completed:
                badge(systemName: "checkmark", fill: Color.success)
            case .failed:
                badge(systemName: "xmark", fill: Color.danger)
            case .none:
                Image(systemName: "circle.dotted")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.secondary.opacity(0.7))
                    .padding(2.5)
                    .background(Circle().fill(Color.oracleInk.opacity(0.85)))
                    .overlay(Circle().stroke(Color.hairline, lineWidth: OracleHairline.width))
            }
        }
        .onAppear { startAnimation() }
        .onChange(of: status) { _, _ in startAnimation() }
        .onChange(of: reduceMotion) { _, _ in startAnimation() }
    }

    private func badge(systemName: String, fill: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 16, height: 16)
            .background(Circle().fill(fill))
            .overlay(Circle().stroke(Color.hairline, lineWidth: OracleHairline.width))
    }

    private func startAnimation() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isPulsing = false
            rotation = 0
        }
        guard !reduceMotion else { return }
        switch status {
        case .pending:
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        case .running:
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        default:
            break
        }
    }
}

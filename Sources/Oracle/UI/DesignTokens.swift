import SwiftUI

// One token system for the whole panel: spacing, radius, hairlines, glass
// fills, semantic colours, orb palettes and the quiet hover/press motion.
// Nothing tilts. Loops are calm (2.5–4s) and stop under Reduce Motion.

enum OracleSpacing {
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 24
    static let s6: CGFloat = 32
    static let s7: CGFloat = 48
}

enum OracleRadius {
    static let panel: CGFloat = 22
    static let card: CGFloat = 14
    static let confirmation: CGFloat = 18
    static let bubble: CGFloat = 18
    static let control: CGFloat = 10
    static let dock: CGFloat = 28
    static let chip: CGFloat = 12
}

enum OracleHairline {
    static let width: CGFloat = 1
}

enum OracleMotion {
    static let hoverIn = Animation.easeOut(duration: 0.15)
    static let hoverOut = Animation.easeOut(duration: 0.12)
    static let press = Animation.easeOut(duration: 0.09)
    static let panel = Animation.spring(response: 0.4, dampingFraction: 1.0, blendDuration: 0)
    static let fade = Animation.easeOut(duration: 0.2)
}

extension Color {
    /// Deep warm ink behind the glass.
    static let oracleInk = Color(red: 0.075, green: 0.065, blue: 0.055)
    /// Ember: warm amber/copper accent.
    static let ember = Color(red: 0.89, green: 0.48, blue: 0.16)
    static let emberDeep = Color(red: 0.72, green: 0.34, blue: 0.10)
    static let emberSoft = Color(red: 0.96, green: 0.66, blue: 0.32)
    static let oracleTeal = Color(red: 0.16, green: 0.78, blue: 0.68)
    /// Steel blue (never indigo/violet).
    static let oracleSlate = Color(red: 0.52, green: 0.66, blue: 0.80)
    static let toolSky = Color(red: 0.35, green: 0.65, blue: 0.85)
    static let success = Color(red: 0.36, green: 0.76, blue: 0.47)
    static let warning = Color(red: 0.94, green: 0.71, blue: 0.24)
    static let danger = Color(red: 0.92, green: 0.42, blue: 0.36)

    static let glassFill = Color.white.opacity(0.05)
    static let glassFillStrong = Color.white.opacity(0.09)
    static let hairline = Color.white.opacity(0.10)
    static let hairlineStrong = Color.white.opacity(0.16)
}

// MARK: - Orb palettes (9 colours each, 3×3 MeshGradient)

struct OrbPalette {
    var idle: [Color]
    var listening: [Color]
    var thinking: [Color]
    var speaking: [Color]
    var neutral: [Color]

    func colors(for state: AssistantState) -> [Color] {
        switch state {
        case .idle: return idle
        case .listening: return listening
        case .thinking: return thinking
        case .speaking: return speaking
        case .transcribing, .toolExecuting: return neutral
        }
    }

    func accent(for state: AssistantState) -> Color {
        let palette = colors(for: state)
        return palette.count > 4 ? palette[4] : .ember
    }
}

private func paletteColor(_ hex: UInt32) -> Color {
    Color(
        red: Double((hex >> 16) & 0xFF) / 255.0,
        green: Double((hex >> 8) & 0xFF) / 255.0,
        blue: Double(hex & 0xFF) / 255.0
    )
}

extension OrbTheme {
    var orbPalette: OrbPalette {
        switch self {
        case .ember:
            return OrbPalette(
                idle: [0x9A4A1F, 0xC97A2B, 0xE8A34C, 0xB45F22, 0xD98A35, 0x8C3F18, 0xC06A24, 0xE0B36A, 0xA85B26].map(paletteColor),
                listening: [0xD97706, 0xF2B134, 0xF5D67B, 0xE8930C, 0xFFC94D, 0xC96A12, 0xF0A832, 0xF7DC8F, 0xDD8A1E].map(paletteColor),
                thinking: [0x8C4A1D, 0xA85E24, 0xC7772E, 0x96501F, 0xB96A28, 0x7A3E17, 0xAD6526, 0xD99A4E, 0x9A5520].map(paletteColor),
                speaking: [0xC96A18, 0xE89A2E, 0xF2C063, 0xD97E20, 0xF0B34A, 0xB45F16, 0xE8A63C, 0xF7D08A, 0xCB741F].map(paletteColor),
                neutral: [0x5C564F, 0x6E675E, 0x847B6F, 0x625B52, 0x766E63, 0x544E47, 0x6B6459, 0x91887B, 0x5A544C].map(paletteColor)
            )
        case .teal:
            return OrbPalette(
                idle: [0x0F766E, 0x14A08F, 0x3EC6B0, 0x12877A, 0x22B8A4, 0x0B655C, 0x17967F, 0x5FD4BE, 0x147A6B].map(paletteColor),
                listening: [0x0EA5A4, 0x2DD4BF, 0x7DF0DC, 0x14B8A6, 0x5EEAD4, 0x0D9488, 0x2EC4B6, 0x99F6E4, 0x14A8A0].map(paletteColor),
                thinking: [0x115E59, 0x178A7E, 0x2AA79A, 0x13685F, 0x1E9C8A, 0x0D4F4A, 0x16806F, 0x3FBFAC, 0x125E56].map(paletteColor),
                speaking: [0x0D9488, 0x2AB7A5, 0x6EDCC8, 0x12A594, 0x45D6C2, 0x0B7A6E, 0x25B09E, 0x8FE8D8, 0x10937F].map(paletteColor),
                neutral: [0x486663, 0x587C76, 0x6E938C, 0x4F716B, 0x64857E, 0x3D5A56, 0x55756E, 0x7FA39B, 0x4A6B66].map(paletteColor)
            )
        case .slate:
            return OrbPalette(
                idle: [0x47617C, 0x5D7E9E, 0x7E9AB4, 0x506A86, 0x6E8CA9, 0x3C556E, 0x5F7E9A, 0x93ACC2, 0x4C657F].map(paletteColor),
                listening: [0x5B84AD, 0x7AA6CC, 0xA8C6DE, 0x6B97BC, 0x92B4D4, 0x4E759C, 0x7FA8CC, 0xBCD2E6, 0x638DB2].map(paletteColor),
                thinking: [0x3E556E, 0x52718E, 0x6E8CA6, 0x465F78, 0x5F7E9B, 0x354B5F, 0x4E6A84, 0x819DB6, 0x415A70].map(paletteColor),
                speaking: [0x557696, 0x7193B2, 0x9DBBD4, 0x6386A6, 0x86A8C4, 0x476A86, 0x7496B4, 0xB4CBE0, 0x5C7E9C].map(paletteColor),
                neutral: [0x565E66, 0x68727C, 0x7E8892, 0x5E666F, 0x74808A, 0x4C545C, 0x646E77, 0x8D979F, 0x59636B].map(paletteColor)
            )
        }
    }
}

// MARK: - Glass surface

struct OracleGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = OracleRadius.card
    var fill: Color = .glassFill

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.hairline, lineWidth: OracleHairline.width)
            )
    }
}

extension View {
    func oracleGlass(cornerRadius: CGFloat = OracleRadius.card, fill: Color = .glassFill) -> some View {
        modifier(OracleGlassModifier(cornerRadius: cornerRadius, fill: fill))
    }
}

// MARK: - Hover / press micro-interactions

struct PanelHeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.75 : 1.0)
            .animation(OracleMotion.press, value: configuration.isPressed)
    }
}

struct HoverScaleModifier: ViewModifier {
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovering ? 1.04 : 1.0)
            .opacity(isHovering ? 1.0 : 0.92)
            .onHover { hovering in
                withAnimation(hovering ? OracleMotion.hoverIn : OracleMotion.hoverOut) {
                    isHovering = hovering
                }
            }
    }
}

extension View {
    func oracleHoverScale() -> some View {
        modifier(HoverScaleModifier())
    }
}

/// Icon-only header button: quiet at rest, answers the pointer with a
/// small scale step on hover and a press dip. Reports keyboard focus so
/// the panel can reveal hover-hidden chrome for keyboard users too.
struct PanelHeaderButton: View {
    let systemName: String
    let helpText: String
    var onFocusChange: ((Bool) -> Void)? = nil
    let action: () -> Void

    @State private var isHovering = false
    @FocusState private var isFocused

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isHovering || isFocused ? Color.primary : Color.secondary)
                .frame(width: 32, height: 32)
                .contentShape(Circle())
                .scaleEffect(isHovering ? 1.04 : 1.0)
        }
        .buttonStyle(PanelHeaderButtonStyle())
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in
            onFocusChange?(focused)
        }
        .onHover { hovering in
            withAnimation(hovering ? OracleMotion.hoverIn : OracleMotion.hoverOut) {
                isHovering = hovering
            }
        }
        .help(helpText)
        .accessibilityLabel(helpText)
    }
}

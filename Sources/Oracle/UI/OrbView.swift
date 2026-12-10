import SwiftUI

struct OrbView: View {
    let state: AssistantState
    var size: CGFloat = 110
    var rimIsBright: Bool = false

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pulse = false
    @State private var rotation: Double = 0
    @State private var meshPhase: Double = 0

    private enum Kind: Equatable {
        case idle, listening, thinking, speaking, busy
    }

    private var kind: Kind {
        switch state {
        case .idle: return .idle
        case .listening: return .listening
        case .thinking: return .thinking
        case .speaking: return .speaking
        case .transcribing, .toolExecuting: return .busy
        }
    }

    private var palette: OrbPalette {
        appState.settings.orbTheme.orbPalette
    }

    private var colors: [Color] {
        palette.colors(for: state)
    }

    private var volume: Double {
        if case .listening(let value) = state {
            return min(max(value, 0), 1)
        }
        return 0
    }

    private var currentScale: CGFloat {
        let base: CGFloat
        switch kind {
        case .idle:
            base = reduceMotion ? 1.0 : (pulse ? 1.035 : 1.0)
        case .listening:
            base = 1.04 + CGFloat(volume) * 0.06
        case .thinking:
            base = 1.03
        case .speaking:
            base = reduceMotion ? 1.03 : (pulse ? 1.07 : 1.0)
        case .busy:
            base = reduceMotion ? 1.01 : (pulse ? 1.03 : 0.99)
        }
        return base
    }

    private func meshPoints(phase: Double) -> [SIMD2<Float>] {
        let s = Float(sin(phase * .pi * 2) * 0.06)
        let c = Float(cos(phase * .pi * 2) * 0.06)
        return [
            .init(x: 0 + c, y: 0 + s),
            .init(x: 0.5 + s, y: 0 - c),
            .init(x: 1 - c, y: 0 + s),
            .init(x: 0 - s, y: 0.5 + c),
            .init(x: 0.5 + c, y: 0.5 + s),
            .init(x: 1 - s, y: 0.5 - c),
            .init(x: 0 + c, y: 1 - s),
            .init(x: 0.5 - c, y: 1 + s),
            .init(x: 1 - c, y: 1 - s)
        ]
    }

    private var accessibilityText: String {
        switch state {
        case .idle: return "Oracle is ready"
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking"
        case .transcribing: return "Transcribing"
        case .toolExecuting: return "Running a tool"
        }
    }

    var body: some View {
        ZStack {
            // One soft halo only.
            Circle()
                .fill(
                    MeshGradient(
                        width: 3, height: 3,
                        points: meshPoints(phase: meshPhase),
                        colors: colors.map { $0.opacity(0.28) }
                    )
                )
                .frame(width: size * 1.35, height: size * 1.35)
                .blur(radius: size * 0.18)
                .scaleEffect(currentScale)

            ZStack {
                Circle()
                    .fill(
                        MeshGradient(
                            width: 3, height: 3,
                            points: meshPoints(phase: meshPhase),
                            colors: colors
                        )
                    )
                    .frame(width: size, height: size)

                Circle()
                    .stroke(
                        Color.white.opacity(rimIsBright ? 0.55 : 0.18),
                        lineWidth: rimIsBright ? 1.6 : OracleHairline.width
                    )
                    .frame(width: size, height: size)

                Circle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: size * 0.42, height: size * 0.42)
                    .blur(radius: size * 0.09)
                    .offset(y: -size * 0.18)
            }
            .scaleEffect(currentScale)

            // Thinking: three sparks orbiting the orb.
            if kind == .thinking {
                thinkingSparks
            }

            // Speaking: one slow liquid ripple ring.
            if kind == .speaking {
                Circle()
                    .stroke(colors[1].opacity(reduceMotion ? 0.18 : (pulse ? 0.05 : 0.35)), lineWidth: 2)
                    .frame(width: size * (reduceMotion ? 1.12 : (pulse ? 1.32 : 1.08)),
                           height: size * (reduceMotion ? 1.12 : (pulse ? 1.32 : 1.08)))
                    .accessibilityHidden(true)
            }

            // Listening: equalizer tick ring driven by live volume.
            if kind == .listening {
                waveformRing
            }

            // Busy states: muted orb + a tool-glyph satellite at 45°.
            if kind == .busy {
                satellite
                    .transition(.opacity)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .onAppear { startAnimations() }
        .onChange(of: kind) { _, _ in startAnimations() }
        .onChange(of: reduceMotion) { _, _ in startAnimations() }
    }

    // MARK: - State silhouettes

    private var thinkingSparks: some View {
        let sparkColors = [colors[4], colors[1], colors[7]]
        return ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(sparkColors[index])
                    .frame(width: 6, height: 6)
                    .offset(y: -(size / 2 + 10))
                    .rotationEffect(.degrees(rotation + Double(index) * 120))
            }
        }
        .transition(.opacity)
        .accessibilityHidden(true)
    }

    private func ringCanvas(ticks: Int, time: Double) -> some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let radius = size / 2 + 8
            for index in 0..<ticks {
                let angle = Double(index) * 2 * .pi / Double(ticks)
                let wave = 0.5 + 0.5 * sin(time * 6 + Double(index) * 1.7)
                let length = 4 + 18 * CGFloat(volume) * (0.35 + 0.65 * CGFloat(wave)) + 2 * CGFloat(wave)
                let direction = CGVector(dx: cos(angle), dy: sin(angle))
                let start = CGPoint(x: center.x + direction.dx * radius,
                                    y: center.y + direction.dy * radius)
                let end = CGPoint(x: center.x + direction.dx * (radius + length),
                                  y: center.y + direction.dy * (radius + length))
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)
                context.stroke(path, with: .color(colors[4].opacity(0.9)),
                               style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
        .frame(width: size * 1.5, height: size * 1.5)
    }

    private var waveformRing: some View {
        Group {
            if reduceMotion {
                ringCanvas(ticks: 28, time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    ringCanvas(ticks: 28, time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .transition(.opacity)
        .accessibilityHidden(true)
    }

    private var satellite: some View {
        let info: (icon: String, color: Color, label: String)
        switch state {
        case .toolExecuting(let name):
            info = ToolGlyph.info(for: name)
        default:
            info = ("text.bubble.fill", colors[4], "Transcribing")
        }
        let diameter = max(18, size * 0.28)
        return ZStack {
            Circle()
                .fill(Color.oracleInk.opacity(0.9))
                .frame(width: diameter, height: diameter)
            Circle()
                .stroke(Color.hairline, lineWidth: OracleHairline.width)
                .frame(width: diameter, height: diameter)
            Image(systemName: info.icon)
                .font(.system(size: diameter * 0.42, weight: .semibold))
                .foregroundStyle(info.color)
        }
        .offset(x: size * 0.36, y: -size * 0.36)
        .accessibilityHidden(true)
    }

    // MARK: - Animation lifecycle (calm 2.5–4s cycles, frozen under Reduce Motion)

    private func startAnimations() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            pulse = false
            rotation = 0
            meshPhase = 0
        }
        guard !reduceMotion else { return }
        switch kind {
        case .idle:
            // Breathing blob: a 4s cycle.
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        case .listening:
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                meshPhase = 1
            }
        case .thinking:
            withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) {
                rotation = 360
            }
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                meshPhase = 1
            }
        case .speaking:
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                meshPhase = 1
            }
        case .busy:
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

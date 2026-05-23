import SwiftUI

struct OrbView: View {
    let state: AssistantState
    
    @State private var pulsePhase = 0.0
    @State private var rotation = 0.0
    @State private var meshOffset = 0.0
    @State private var innerRotation = 0.0
    @State private var glowShift = 0.0
    
    private var orbColors: [Color] {
        switch state {
        case .idle:
            return [
                .purple.opacity(0.8), .indigo.opacity(0.6), .blue.opacity(0.5),
                .indigo.opacity(0.7), .purple.opacity(0.9), .blue.opacity(0.4),
                .blue.opacity(0.6), .purple.opacity(0.7), .indigo.opacity(0.8)
            ]
        case .listening:
            return [
                .green.opacity(0.8), .teal.opacity(0.6), .cyan.opacity(0.5),
                .teal.opacity(0.7), .green.opacity(0.9), .cyan.opacity(0.4),
                .cyan.opacity(0.6), .green.opacity(0.7), .teal.opacity(0.8)
            ]
        case .thinking:
            return [
                .orange.opacity(0.8), .pink.opacity(0.6), .red.opacity(0.5),
                .pink.opacity(0.7), .orange.opacity(0.9), .red.opacity(0.4),
                .red.opacity(0.6), .orange.opacity(0.7), .pink.opacity(0.8)
            ]
        case .speaking:
            return [
                .purple.opacity(0.9), .blue.opacity(0.7), .pink.opacity(0.6),
                .blue.opacity(0.8), .purple.opacity(1.0), .pink.opacity(0.5),
                .pink.opacity(0.7), .purple.opacity(0.8), .blue.opacity(0.9)
            ]
        case .transcribing, .toolExecuting:
            return [
                .gray.opacity(0.6), .gray.opacity(0.5), .gray.opacity(0.4),
                .gray.opacity(0.5), .gray.opacity(0.7), .gray.opacity(0.4),
                .gray.opacity(0.5), .gray.opacity(0.6), .gray.opacity(0.5)
            ]
        }
    }
    
    private var baseScale: CGFloat {
        switch state {
        case .idle: 1.0
        case .listening: 1.05
        case .thinking: 1.1
        case .speaking: 1.08
        case .transcribing: 1.0
        case .toolExecuting: 1.0
        }
    }
    
    private var volumeScale: CGFloat {
        if case .listening(let volume) = state {
            return CGFloat(volume) * 0.3
        }
        return 0
    }
    
    private func animatedMeshPoints(phase: Double) -> [SIMD2<Float>] {
        let s = Float(sin(phase * .pi * 2) * 0.08)
        let c = Float(cos(phase * .pi * 2) * 0.08)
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
    
    var body: some View {
        ZStack {
            // Outer glow rings
            ForEach(0..<3) { i in
                Circle()
                    .fill(
                        MeshGradient(
                            width: 3, height: 3,
                            points: animatedMeshPoints(phase: meshOffset + Double(i) * 0.3),
                            colors: orbColors.map { $0.opacity(0.3 - Double(i) * 0.08) }
                        )
                    )
                    .frame(width: 100 + CGFloat(i) * 30, height: 100 + CGFloat(i) * 30)
                    .scaleEffect(baseScale + volumeScale + pulseAnimation(for: i))
                    .blur(radius: CGFloat(16 + i * 8))
                    .rotationEffect(.degrees(glowShift * (i % 2 == 0 ? 1 : -1)))
            }
            
            // Main orb
            Circle()
                .fill(
                    MeshGradient(
                        width: 3, height: 3,
                        points: animatedMeshPoints(phase: meshOffset),
                        colors: orbColors
                    )
                )
                .frame(width: 70, height: 70)
                .overlay(
                    Circle()
                        .stroke(.white.opacity(0.2), lineWidth: 0.8)
                )
                .scaleEffect(baseScale + volumeScale)
                .shadow(color: orbColors[4].opacity(0.5), radius: 20, x: 0, y: 0)
            
            // Counter-rotating inner gradient layer
            Circle()
                .fill(
                    MeshGradient(
                        width: 3, height: 3,
                        points: animatedMeshPoints(phase: -meshOffset * 1.5),
                        colors: orbColors.map { $0.opacity(0.35) }
                    )
                )
                .frame(width: 55, height: 55)
                .blendMode(.overlay)
                .rotationEffect(.degrees(innerRotation))
            
            // Inner highlight
            Circle()
                .fill(.white.opacity(0.15))
                .frame(width: 35, height: 35)
                .blur(radius: 10)
                .offset(y: -14)
                .scaleEffect(baseScale + volumeScale * 0.5)
            
            // Thinking rotation ring
            if case .thinking = state {
                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(
                        AngularGradient(
                            colors: [.purple, .blue, .pink, .purple],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .frame(width: 90, height: 90)
                    .rotationEffect(.degrees(rotation))
            }
            
            // Listening waveform ring
            if case .listening = state {
                Circle()
                    .stroke(
                        Color.green.opacity(0.4 + Double(volumeScale)),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5])
                    )
                    .frame(width: 85 + CGFloat(volumeScale * 40), height: 85 + CGFloat(volumeScale * 40))
                    .rotationEffect(.degrees(-rotation * 0.5))
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulsePhase = 1.0
            }
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                rotation = 360
            }
            withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                meshOffset = 1.0
            }
            withAnimation(.linear(duration: 3.0).repeatForever(autoreverses: false)) {
                innerRotation = -360
            }
            withAnimation(.easeInOut(duration: 6.0).repeatForever(autoreverses: true)) {
                glowShift = 15
            }
        }
    }
    
    private func pulseAnimation(for index: Int) -> CGFloat {
        let offset = Double(index) * 0.5
        let value = sin((pulsePhase + offset) * .pi * 2)
        return CGFloat(value * 0.08)
    }
}

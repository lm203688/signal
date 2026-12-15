import SwiftUI

struct SignalDarkView: View {
    @ObservedObject var game: SignalGame
    let onDone: () -> Void

    private var glow: Double {
        switch game.heard {
        case .onYou: return 0.55
        case .near: return 0.30
        case .distant: return 0.14
        case .silent: return 0.05
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Ink.ground.ignoresSafeArea()
                RadialGradient(colors: [Ink.latent.opacity(glow), .clear],
                               center: .center, startRadius: 8,
                               endRadius: min(geo.size.width, geo.size.height) * 0.75)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 8)
                    echo
                    Spacer(minLength: 8)
                    compass
                    Spacer(minLength: 10)
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Caption(text: "FLOOR \(game.floorIndex + 1) / \(SignalRules.floors)")
                Spacer()
                Text("NOISE \(game.resonance)")
                    .font(Face.label(10)).tracking(1.2)
                    .foregroundStyle(game.resonance >= SignalRules.loudThreshold ? Ink.alarm : Ink.dim)
            }
            Text(game.floorName)
                .font(Face.mono(21, weight: .bold))
                .foregroundStyle(Ink.body)
            Meter(value: game.resonance, total: SignalRules.stressCapNoise,
                  tint: game.resonance >= SignalRules.loudThreshold ? Ink.alarm : Ink.latent, height: 3)
        }
    }

    private var echo: some View {
        VStack(spacing: 12) {
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(Ink.latent.opacity(Double(3 - ring) * 0.16 + glow * 0.3), lineWidth: 1)
                        .frame(width: 100 + CGFloat(ring) * 46, height: 100 + CGFloat(ring) * 46)
                }
                Circle()
                    .fill(Ink.body.opacity(0.9))
                    .frame(width: 5, height: 5)
            }
            .frame(height: 200)

            VStack(spacing: 4) {
                Text(game.heard.label)
                    .font(Face.mono(20, weight: .bold))
                    .foregroundStyle(game.heard == .onYou ? Ink.alarm : Ink.body)
                Text(game.heard.note)
                    .font(Face.label(10)).tracking(1.0)
                    .foregroundStyle(Ink.dim)
                if let d = game.revealedDistance {
                    Text("PING \(d) ROOMS")
                        .font(Face.label(9)).tracking(1.2).foregroundStyle(Ink.latent)
                }
            }
        }
    }

    private var compass: some View {
        VStack(spacing: 8) {
            stepButton("▲", 0, -1)
            HStack(spacing: 8) {
                stepButton("◀", -1, 0)
                VStack(spacing: 2) {
                    Text("STEPS \(game.steps)")
                        .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim)
                    Text("MARKS \(game.marks)")
                        .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim)
                }
                .frame(width: 92)
                stepButton("▶", 1, 0)
            }
            stepButton("▼", 0, 1)
            HStack(spacing: 8) {
                Button {
                    game.listen()
                } label: {
                    Text("LISTEN")
                        .font(Face.mono(13, weight: .semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(Ink.latent.opacity(0.12))
                        .overlay(Rectangle().stroke(Ink.latent.opacity(0.5), lineWidth: 1))
                        .foregroundStyle(Ink.latent)
                }
                .buttonStyle(.plain)
                Button {
                    game.abandon()
                } label: {
                    Text("STOP")
                        .font(Face.label(10)).tracking(1.2)
                        .frame(width: 84).padding(.vertical, 11)
                        .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
                        .foregroundStyle(Ink.dim)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func stepButton(_ glyph: String, _ dx: Int, _ dy: Int) -> some View {
        Button {
            game.move(dx, dy)
        } label: {
            Text(glyph)
                .font(Face.mono(18, weight: .medium))
                .frame(width: 64, height: 50)
                .background(Ink.panel)
                .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
                .foregroundStyle(Ink.body)
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            SheetRule()
            Text(game.logLine)
                .font(Face.label(10)).tracking(1.0)
                .foregroundStyle(Ink.dim)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                onDone()
            } label: {
                Text("GIVE UP THE FLOOR")
                    .font(Face.label(9)).tracking(1.2)
                    .foregroundStyle(Ink.dim.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
    }
}

struct SignalReportView: View {
    @ObservedObject var game: SignalGame
    let onDone: () -> Void

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    Caption(text: "SIGNAL REPORT")
                    Text(game.verdict.title)
                        .font(Face.mono(26, weight: .bold))
                        .foregroundStyle(game.verdict == .erased ? Ink.alarm : Ink.latent)
                    Text(game.verdict.line)
                        .font(Face.mono(11)).foregroundStyle(Ink.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    SheetRule()
                    HStack(spacing: 18) {
                        stat("FLOORS", min(game.floorIndex, SignalRules.floors))
                        stat("MARKS", game.marks)
                        stat("NOISE", game.resonance)
                        stat("SCORE", game.score)
                    }
                    SheetRule()
                    InstrumentButton(title: "OPEN A FRESH FLOOR") {
                        onDone()
                    }
                    .padding(.top, 4)
                }
                .padding(18)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
        }
        .background(Ink.ground)
    }

    private func stat(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(Face.label(8)).tracking(1.1).foregroundStyle(Ink.dim)
            Text("\(value)").font(Face.mono(18, weight: .semibold)).foregroundStyle(Ink.body)
        }
    }
}

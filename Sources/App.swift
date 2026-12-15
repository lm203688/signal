import SwiftUI

@main
struct SignalApp: App {
    @StateObject private var progress = SignalProgress()

    var body: some Scene {
        WindowGroup {
            SignalRoot()
                .environmentObject(progress)
                .preferredColorScheme(.dark)
                .tint(Ink.latent)
        }
    }
}

struct SignalRoot: View {
    private var route: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            if let route {
                SignalPreview(name: route)
            } else {
                SignalHome()
            }
        }
    }
}

struct SignalPreview: View {
    let name: String

    var body: some View {
        switch name {
        case "dark":
            SignalDarkView(game: SignalGame.previewDark()) {}
        case "near":
            SignalDarkView(game: SignalGame.previewNear()) {}
        case "report":
            SignalReportView(game: SignalGame.previewReport()) {}
        case "erased":
            SignalReportView(game: SignalGame.previewErased()) {}
        default:
            SignalHome()
        }
    }
}

struct SignalHome: View {
    @EnvironmentObject private var progress: SignalProgress
    @State private var session: Run?

    struct Run: Identifiable {
        let id = UUID()
        let game: SignalGame
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 13) {
                    masthead
                    dailyCard
                    runCard
                    senses
                    rules
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
            .background(Ink.ground)
        }
        .fullScreenCover(item: $session) { item in
            Descending(game: item.game) { session = nil }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caption(text: "COMPILE ERRORS")
            Text("SIGNAL")
                .font(Face.mono(34, weight: .bold))
                .foregroundStyle(Ink.body)
            Text("The archive has gone dark and something is sweeping the invalid data out of it. You cannot see the floor. You can only hear how close it is, and every step you take is another sound it can follow.")
                .font(Face.mono(11)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            SheetRule().padding(.top, 4)
        }
    }

    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caption(text: "DAILY DESCENT")
                Spacer()
                Text(SignalGame.todayKey())
                    .font(Face.label(10)).tracking(1.2).foregroundStyle(Ink.latent)
            }
            Text("THE SAME TWELVE FLOORS FOR EVERYONE")
                .font(Face.mono(17, weight: .semibold)).foregroundStyle(Ink.body)
            Text("One seed per date: the same walls, the same exits and the same sweeper route, for every reader who goes down today.")
                .font(Face.mono(10)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            InstrumentButton(title: "DESCEND TODAY'S STACK") {
                Tap.settle()
                session = Run(game: SignalGame(seedKey: SignalGame.todayKey(), isDaily: true))
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Ink.panel)
        .overlay(Rectangle().stroke(Ink.latent.opacity(0.35), lineWidth: 1))
    }

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Caption(text: "FRESH DESCENT")
                Spacer()
                Text("BEST FLOOR \(progress.bestFloor)")
                    .font(Face.label(10)).tracking(1.2).foregroundStyle(Ink.dim)
            }
            Text("Twelve floors nobody has walked yet, and a sweeper that has not heard you.")
                .font(Face.mono(11)).foregroundStyle(Ink.dim)
            InstrumentButton(title: "OPEN A NEW STACK") {
                Tap.settle()
                session = Run(game: SignalGame(seedKey: "STACK-\(Int.random(in: 1000...9999))"))
            }
            HStack(spacing: 14) {
                Text("RUNS \(progress.runs)")
                Text("BOTTOMS \(progress.bottoms)")
                Spacer()
            }
            .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim)
        }
        .padding(14)
        .background(Ink.panel)
    }

    private var senses: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "WHAT YOU CAN HEAR")
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading),
                                GridItem(.flexible(), alignment: .leading)], spacing: 9) {
                legend("ON YOU", "One or two rooms away. Move wrong once.")
                legend("NEAR", "Inside the walls around you.")
                legend("DISTANT", "Still moving, still far.")
                legend("PING", "Listen and you get the exact distance once.")
            }
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func legend(_ title: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Face.mono(11, weight: .semibold)).foregroundStyle(Ink.body)
            Text(note).font(Face.mono(9)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "HOW A FLOOR WORKS")
            ruleLine("1", "Every step you take adds noise. Standing still and listening takes two away.")
            ruleLine("2", "The sweeper follows the noise. Above six it moves two rooms per turn instead of one.")
            ruleLine("3", "One sound mark per floor. Taking it quiets you and keeps it out of the archive.")
            ruleLine("4", "Reach the exit and the next floor opens. If it enters your room, the run is over.")
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func ruleLine(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(Face.mono(11, weight: .semibold))
                .foregroundStyle(Ink.latent).frame(width: 14, alignment: .leading)
            Text(text).font(Face.mono(10)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            SheetRule()
            Text("OFFLINE · NO ACCOUNT · NO ADS · NO PURCHASES")
                .font(Face.label(9)).tracking(1.3).foregroundStyle(Ink.dim)
            Text("A Compile Errors listening game")
                .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim.opacity(0.7))
        }
        .padding(.top, 4)
    }
}

struct Descending: View {
    @ObservedObject var game: SignalGame
    let onClose: () -> Void
    @EnvironmentObject private var progress: SignalProgress

    var body: some View {
        Group {
            if game.runEnded {
                SignalReportView(game: game) {
                    progress.record(floor: game.floorIndex, bottom: game.verdict == .bottom)
                    onClose()
                }
            } else {
                SignalDarkView(game: game) {
                    game.abandon()
                }
            }
        }
    }
}

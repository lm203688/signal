import Foundation
import SwiftUI

@MainActor
final class SignalGame: ObservableObject {
    @Published private(set) var floorIndex: Int = 0
    @Published private(set) var floor: SignalFloor
    @Published private(set) var player: SignalPoint
    @Published private(set) var resonance: Int = 0
    @Published private(set) var marks: Int = 0
    @Published private(set) var steps: Int = 0
    @Published private(set) var phase: SignalPhase = .dark
    @Published var verdict: SignalVerdict = .erased
    @Published private(set) var logLine: String = "THE FLOOR IS DARK. EVERY STEP YOU TAKE IS A SOUND."
    @Published private(set) var heard: Hearing = .silent
    @Published private(set) var revealedDistance: Int?
    @Published private(set) var caught: Bool = false
    @Published private(set) var collectsAt: SignalPoint?

    private var rng: SignalRandom
    private let seedKey: String
    let isDaily: Bool

    init(seedKey: String, isDaily: Bool = false) {
        self.seedKey = seedKey
        self.isDaily = isDaily
        var seed = UInt64(bitPattern: Int64(seedKey.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }))
        seed = seed &* 0x100000001B3 &+ UInt64(seedKey.count)
        self.rng = SignalRandom(seed: seed)
        let built = SignalGame.buildFloor(index: 0, rng: &rng)
        self.floor = built
        self.player = built.start
        self.collectsAt = built.mark
        self.heard = SignalGame.band(from: SignalPath.distance(from: built.start, to: built.sweeper, floor: built) ?? 99)
    }

    init(fixture floor: SignalFloor, player: SignalPoint, floorIndex: Int, resonance: Int, marks: Int,
         steps: Int, phase: SignalPhase = .dark, verdict: SignalVerdict = .erased,
         logLine: String, caught: Bool = false, revealedDistance: Int? = nil,
         collectsAt: SignalPoint? = nil) {
        self.seedKey = "FIXTURE"
        self.isDaily = false
        var seed: UInt64 = 3
        seed = seed &* 0x100000001B3 &+ 5
        self.rng = SignalRandom(seed: seed)
        self.floor = floor
        self.player = player
        self.floorIndex = floorIndex
        self.resonance = resonance
        self.marks = marks
        self.steps = steps
        self.phase = phase
        self.verdict = verdict
        self.logLine = logLine
        self.caught = caught
        self.revealedDistance = revealedDistance
        self.collectsAt = collectsAt ?? floor.mark
        self.heard = SignalGame.band(from: SignalPath.distance(from: player, to: floor.sweeper, floor: floor) ?? 99)
    }

    // MARK: Generation

    static func buildFloor(index: Int, rng: inout SignalRandom) -> SignalFloor {
        let size = min(SignalRules.maxSize, SignalRules.baseSize + index / 3)
        var blocked: Set<SignalPoint> = []
        let target = Int(Double(size * size) * 0.24)
        var attempts = 0
        while blocked.count < target && attempts < target * 8 {
            blocked.insert(SignalPoint(x: rng.int(size), y: rng.int(size)))
            attempts += 1
        }
        let start = SignalPoint(x: rng.int(size), y: rng.int(size))
        blocked.remove(start)
        var probe = SignalFloor(size: size, blocked: blocked, start: start,
                                exit: SignalPoint(x: 0, y: 0), sweeper: start, mark: start)
        // exit = the furthest reachable room from the start
        var reachable: [(SignalPoint, Int)] = []
        for y in 0..<size {
            for x in 0..<size {
                let p = SignalPoint(x: x, y: y)
                if let d = SignalPath.distance(from: start, to: p, floor: probe) {
                    reachable.append((p, d))
                }
            }
        }
        let exit = reachable.max { a, b in a.1 < b.1 }?.0 ?? start
        probe.exit = exit
        blocked.remove(exit)
        probe.blocked = blocked
        // sweeper enters well away from the start
        let sweeper = reachable.filter { $0.1 >= 4 && $0.0 != exit }.max { a, b in a.1 < b.1 }?.0
            ?? reachable.max { a, b in a.1 < b.1 }?.0 ?? start
        probe.sweeper = sweeper
        // one sound mark, somewhere between start and exit
        let mark = reachable.filter { $0.1 >= 2 && $0.0 != start && $0.0 != exit && $0.0 != sweeper }
            .min { a, b in a.1 < b.1 }?.0 ?? exit
        probe.mark = mark
        return probe
    }

    static func band(from distance: Int) -> Hearing {
        if distance <= SignalRules.nearBand { return .onYou }
        if distance <= SignalRules.farBand { return .near }
        return .distant
    }

    // MARK: Reads

    var runEnded: Bool { phase == .report }
    var floorsDescended: Int { floorIndex }
    var floorName: String { SignalText.floorNames[min(floorIndex, SignalText.floorNames.count - 1)] }
    var markTaken: Bool { collectsAt == nil }

    var sweeperDistance: Int? {
        SignalPath.distance(from: player, to: floor.sweeper, floor: floor)
    }

    var score: Int {
        max(0, floorsDescended * SignalRules.floorScore
            + marks * SignalRules.markScore
            - resonance * SignalRules.noisePenalty)
    }

    // MARK: Actions

    func move(_ dx: Int, _ dy: Int) {
        guard phase == .dark else { return }
        let target = SignalPoint(x: player.x + dx, y: player.y + dy)
        guard target.x >= 0, target.y >= 0, target.x < floor.size, target.y < floor.size,
              !floor.blocked.contains(target) else {
            logLine = "THAT WAY IS WALL. NO SOUND, NO MOVEMENT."
            Tap.missed()
            return
        }
        Tap.ok()
        player = target
        resonance += SignalRules.noisePerStep
        steps += 1

        if let mark = collectsAt, mark == player {
            marks += 1
            resonance = max(0, resonance - SignalRules.markQuiet)
            collectsAt = nil
            logLine = "YOU FOUND A SOUND MARK. THE FLOOR LEARNS YOUR VOICE."
        } else if player == floor.exit {
            descend()
            return
        } else {
            logLine = "STEP \(steps) · NOISE \(resonance)"
        }

        advanceSweeper()
        if caught { return }
        refreshHearing()
    }

    func listen() {
        guard phase == .dark else { return }
        resonance = max(0, resonance - SignalRules.quietPerListen)
        revealedDistance = sweeperDistance
        logLine = "YOU STAND STILL AND LISTEN. NOISE \(resonance)"
        refreshHearing()
        Tap.ok()
    }

    private func refreshHearing() {
        if let d = sweeperDistance {
            heard = SignalGame.band(from: d)
        } else {
            heard = .silent
        }
    }

    private func advanceSweeper() {
        var moved = 0
        let distanceBefore = SignalPath.distance(from: floor.sweeper, to: player, floor: floor) ?? 99
        if distanceBefore == 0 {
            caught = true
            endRun(.erased, message: "IT WAS IN THE ROOM WITH YOU.")
            return
        }
        let passes = resonance >= SignalRules.loudThreshold ? 2 : 1
        for _ in 0..<passes {
            if floor.sweeper == player { break }
            let next = SignalPath.step(from: floor.sweeper, toward: player, in: floor)
            if next == floor.sweeper { break }
            floor.sweeper = next
            moved += 1
            if floor.sweeper == player { break }
        }
        if floor.sweeper == player {
            caught = true
            endRun(.erased, message: "THE SWEEPER FOUND YOU AFTER \(moved) ROOM\(moved == 1 ? "" : "S").")
        }
    }

    private func descend() {
        let nextIndex = floorIndex + 1
        if nextIndex >= SignalRules.floors {
            floorIndex = nextIndex
            endRun(.bottom, message: "THE LAST FLOOR. THE NOISE STOPS.")
            Tap.settle()
            return
        }
        floorIndex = nextIndex
        let built = SignalGame.buildFloor(index: nextIndex, rng: &rng)
        floor = built
        player = built.start
        collectsAt = built.mark
        revealedDistance = nil
        steps = 0
        logLine = "FLOOR \(floorIndex + 1) · \(floorName). LISTEN BEFORE YOU MOVE."
        refreshHearing()
        Tap.settle()
    }

    private func endRun(_ verdict: SignalVerdict, message: String) {
        self.verdict = verdict
        phase = .report
        logLine = message
    }

    /// Give up deliberately: the run is filed at the floor you reached.
    func abandon() {
        guard phase == .dark else { return }
        endRun(floorIndex >= 8 ? .bottom : (floorIndex >= 4 ? .listening : .erased),
               message: "YOU STOP MOVING. THE ARCHIVE FILES YOU AT FLOOR \(floorIndex + 1).")
    }

    // MARK: Keys

    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

// MARK: - Fixtures

extension SignalGame {
    static func fixtureFloor(size: Int = 6, blocked: Set<SignalPoint> = [],
                             start: SignalPoint = SignalPoint(x: 0, y: 0),
                             exit: SignalPoint = SignalPoint(x: 5, y: 5),
                             sweeper: SignalPoint = SignalPoint(x: 4, y: 5),
                             mark: SignalPoint = SignalPoint(x: 2, y: 2)) -> SignalFloor {
        SignalFloor(size: size, blocked: blocked, start: start, exit: exit, sweeper: sweeper, mark: mark)
    }

    static func previewDark() -> SignalGame {
        SignalGame(fixture: fixtureFloor(start: SignalPoint(x: 1, y: 1), sweeper: SignalPoint(x: 5, y: 4),
                                         mark: SignalPoint(x: 3, y: 2)),
                   player: SignalPoint(x: 1, y: 1), floorIndex: 3, resonance: 4, marks: 2, steps: 11,
                   logLine: "STEP 11 · NOISE 4")
    }

    static func previewNear() -> SignalGame {
        SignalGame(fixture: fixtureFloor(start: SignalPoint(x: 2, y: 2), sweeper: SignalPoint(x: 3, y: 4)),
                   player: SignalPoint(x: 2, y: 2), floorIndex: 6, resonance: 7, marks: 4, steps: 21,
                   logLine: "YOU STAND STILL AND LISTEN. NOISE 7",
                   revealedDistance: 2)
    }

    static func previewReport() -> SignalGame {
        SignalGame(fixture: fixtureFloor(), player: SignalPoint(x: 0, y: 0), floorIndex: 12,
                   resonance: 6, marks: 9, steps: 44, phase: .report, verdict: .bottom,
                   logLine: "THE LAST FLOOR. THE NOISE STOPS.")
    }

    static func previewErased() -> SignalGame {
        SignalGame(fixture: fixtureFloor(start: SignalPoint(x: 2, y: 3), sweeper: SignalPoint(x: 2, y: 3)),
                   player: SignalPoint(x: 2, y: 3), floorIndex: 5, resonance: 9, marks: 3, steps: 28,
                   phase: .report, verdict: .erased,
                   logLine: "THE SWEEPER FOUND YOU AFTER 2 ROOMS.", caught: true)
    }
}

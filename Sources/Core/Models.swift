import Foundation

// MARK: - Rules
//
// The archive has gone dark. You cannot see the floor, only hear it: a ping
// tells you how close the sweeper process is, and every step you take is
// another sound it can follow. Descend twelve floors and the noise stops.

enum SignalRules {
    static let floors = 12
    static let baseSize = 6
    static let maxSize = 9
    static let nearBand = 2
    static let farBand = 5
    static let noisePerStep = 1
    static let quietPerListen = 2
    static let markQuiet = 2
    static let marksPerFloor = 1
    static let loudThreshold = 6
    static let floorScore = 30
    static let markScore = 10
    static let noisePenalty = 2
    static let stressCapNoise = 12
}

// MARK: - Grid

struct SignalPoint: Equatable, Hashable {
    var x: Int
    var y: Int
}

enum Hearing: String, Equatable {
    case onYou
    case near
    case distant
    case silent

    var label: String {
        switch self {
        case .onYou: return "ON YOU"
        case .near: return "NEAR"
        case .distant: return "DISTANT"
        case .silent: return "SILENT"
        }
    }

    var note: String {
        switch self {
        case .onYou: return "it is one room away"
        case .near: return "something is moving in the walls"
        case .distant: return "far, and getting further"
        case .silent: return "nothing out there"
        }
    }
}

struct SignalFloor: Equatable {
    var size: Int
    var blocked: Set<SignalPoint>
    var start: SignalPoint
    var exit: SignalPoint
    var sweeper: SignalPoint
    var mark: SignalPoint
}

enum SignalPhase: Equatable {
    case dark
    case report
}

enum SignalVerdict: String, Equatable {
    case bottom
    case listening
    case erased

    var title: String {
        switch self {
        case .bottom: return "THE NOISE STOPS"
        case .listening: return "STILL LISTENING"
        case .erased: return "ERASED"
        }
    }

    var line: String {
        switch self {
        case .bottom: return "Twelve floors down, the archive goes quiet. Whatever was sweeping has nothing left to erase."
        case .listening: return "You are somewhere in the stack with the sound still behind you. The archive keeps the rest."
        case .erased: return "The sweeper found the room you were standing in, and the floor stopped making any sound at all."
        }
    }
}

// MARK: - Random

struct SignalRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x7A1435883D4D5E21 }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func int(_ upper: Int) -> Int {
        guard upper > 0 else { return 0 }
        return Int(next() % UInt64(upper))
    }

    mutating func point(_ size: Int, avoiding: Set<SignalPoint>) -> SignalPoint {
        var p = SignalPoint(x: int(size), y: int(size))
        var guardCount = 0
        while avoiding.contains(p) && guardCount < 40 {
            p = SignalPoint(x: int(size), y: int(size))
            guardCount += 1
        }
        return p
    }
}

// MARK: - Text

enum SignalText {
    static let floorNames = [
        "READ ME", "MANUSCRIPT STACK", "COLD MIRROR", "AISLE OF TAGS",
        "THE FLOOR THAT BREATHES", "SLOW DOOR", "ROOM OF SMALL SOUNDS",
        "PAPER SPINE", "WHAT THE SHELF KEEPS", "BELOW THE INDEX",
        "THE LAST READER", "NOISE FLOOR",
    ]
}

// MARK: - Pathfinding (deterministic)

enum SignalPath {
    static func distance(from: SignalPoint, to: SignalPoint, floor: SignalFloor) -> Int? {
        if from == to { return 0 }
        var queue: [SignalPoint] = [from]
        var seen: [SignalPoint: Int] = [from: 0]
        var head = 0
        while head < queue.count {
            let p = queue[head]
            head += 1
            let d = seen[p] ?? 0
            for n in neighbours(of: p, in: floor) {
                if seen[n] != nil { continue }
                if n == to { return d + 1 }
                seen[n] = d + 1
                queue.append(n)
            }
        }
        return nil
    }

    static func neighbours(of p: SignalPoint, in floor: SignalFloor) -> [SignalPoint] {
        let raw = [SignalPoint(x: p.x + 1, y: p.y), SignalPoint(x: p.x - 1, y: p.y),
                   SignalPoint(x: p.x, y: p.y + 1), SignalPoint(x: p.x, y: p.y - 1)]
        return raw.filter { q in
            q.x >= 0 && q.y >= 0 && q.x < floor.size && q.y < floor.size && !floor.blocked.contains(q)
        }
    }

    /// One greedy step toward a target, deterministic tie-break by distance then index.
    static func step(from: SignalPoint, toward target: SignalPoint, in floor: SignalFloor) -> SignalPoint {
        let options = neighbours(of: from, in: floor)
        let scored = options.map { p -> (SignalPoint, Int) in
            (p, distance(from: p, to: target, floor: floor) ?? 999)
        }
        guard let best = scored.min(by: { a, b in
            if a.1 != b.1 { return a.1 < b.1 }
            if a.0.y != b.0.y { return a.0.y < b.0.y }
            return a.0.x < b.0.x
        }) else { return from }
        return best.0
    }
}

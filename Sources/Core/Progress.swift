import Foundation

@MainActor
final class SignalProgress: ObservableObject {
    @Published var bestFloor: Int { didSet { defaults.set(bestFloor, forKey: Keys.floor) } }
    @Published var runs: Int { didSet { defaults.set(runs, forKey: Keys.runs) } }
    @Published var bottoms: Int { didSet { defaults.set(bottoms, forKey: Keys.bottoms) } }

    private let defaults: UserDefaults
    private enum Keys {
        static let floor = "sn.bestFloor"
        static let runs = "sn.runs"
        static let bottoms = "sn.bottoms"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.bestFloor = defaults.integer(forKey: Keys.floor)
        self.runs = defaults.integer(forKey: Keys.runs)
        self.bottoms = defaults.integer(forKey: Keys.bottoms)
    }

    func record(floor: Int, bottom: Bool) {
        runs += 1
        if floor > bestFloor { bestFloor = floor }
        if bottom { bottoms += 1 }
    }
}

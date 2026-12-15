import XCTest
@testable import Signal

@MainActor
final class SignalEngineTests: XCTestCase {

    private func openFloor(size: Int = 6, start: SignalPoint, exit: SignalPoint,
                           sweeper: SignalPoint, mark: SignalPoint,
                           blocked: Set<SignalPoint> = []) -> SignalFloor {
        SignalFloor(size: size, blocked: blocked, start: start, exit: exit, sweeper: sweeper, mark: mark)
    }

    func testFreshRunStartsOnTheFirstFloor() {
        let game = SignalGame(seedKey: "T")
        XCTAssertEqual(game.floorIndex, 0)
        XCTAssertEqual(game.player, game.floor.start)
        XCTAssertEqual(game.resonance, 0)
        XCTAssertEqual(game.steps, 0)
        XCTAssertEqual(game.marks, 0)
        XCTAssertEqual(game.phase, .dark)
    }

    func testGenerationIsDeterministic() {
        let a = SignalGame(seedKey: "STACK-1234")
        let b = SignalGame(seedKey: "STACK-1234")
        XCTAssertEqual(a.floor, b.floor)
    }

    func testStartAndExitAreWalkable() {
        for seed in ["A", "B", "C"] {
            let game = SignalGame(seedKey: seed)
            XCTAssertFalse(game.floor.blocked.contains(game.floor.start))
            XCTAssertFalse(game.floor.blocked.contains(game.floor.exit))
        }
    }

    func testExitIsReachableFromStart() {
        for seed in ["A", "B", "C", "D"] {
            let game = SignalGame(seedKey: seed)
            XCTAssertNotNil(SignalPath.distance(from: game.floor.start, to: game.floor.exit, floor: game.floor))
        }
    }

    func testFloorSizeGrowsWithDepth() {
        var rng = SignalRandom(seed: 5)
        let shallow = SignalGame.buildFloor(index: 0, rng: &rng)
        let deep = SignalGame.buildFloor(index: 9, rng: &rng)
        XCTAssertEqual(shallow.size, SignalRules.baseSize)
        XCTAssertGreaterThan(deep.size, shallow.size)
        XCTAssertLessThanOrEqual(deep.size, SignalRules.maxSize)
    }

    // MARK: Movement

    func testStepIntoWallIsRefused() {
        let floor = openFloor(start: SignalPoint(x: 2, y: 2), exit: SignalPoint(x: 5, y: 5),
                              sweeper: SignalPoint(x: 5, y: 0), mark: SignalPoint(x: 0, y: 5),
                              blocked: [SignalPoint(x: 1, y: 2)])
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 2, y: 2), floorIndex: 1,
                              resonance: 0, marks: 0, steps: 0, logLine: "")
        game.move(-1, 0)
        XCTAssertEqual(game.player, SignalPoint(x: 2, y: 2))
        XCTAssertEqual(game.resonance, 0)
        XCTAssertEqual(game.steps, 0)
    }

    func testStepAddsNoise() {
        let floor = openFloor(start: SignalPoint(x: 2, y: 2), exit: SignalPoint(x: 5, y: 5),
                              sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 0, y: 0))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 2, y: 2), floorIndex: 1,
                              resonance: 0, marks: 0, steps: 0, logLine: "")
        game.move(1, 0)
        XCTAssertEqual(game.player, SignalPoint(x: 3, y: 2))
        XCTAssertEqual(game.resonance, SignalRules.noisePerStep)
        XCTAssertEqual(game.steps, 1)
    }

    func testListenQuietsAndRevealsDistance() {
        let floor = openFloor(start: SignalPoint(x: 1, y: 1), exit: SignalPoint(x: 5, y: 5),
                              sweeper: SignalPoint(x: 4, y: 1), mark: SignalPoint(x: 0, y: 0))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 1, y: 1), floorIndex: 1,
                              resonance: 5, marks: 0, steps: 3, logLine: "")
        game.listen()
        XCTAssertEqual(game.resonance, 5 - SignalRules.quietPerListen)
        XCTAssertEqual(game.revealedDistance, 3)
        XCTAssertEqual(game.steps, 3)
    }

    func testListenNeverGoesBelowZero() {
        let floor = openFloor(start: SignalPoint(x: 1, y: 1), exit: SignalPoint(x: 5, y: 5),
                              sweeper: SignalPoint(x: 5, y: 4), mark: SignalPoint(x: 0, y: 0))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 1, y: 1), floorIndex: 1,
                              resonance: 0, marks: 0, steps: 0, logLine: "")
        game.listen()
        XCTAssertEqual(game.resonance, 0)
    }

    // MARK: Sweeper

    func testQuietFootstepsMakeItMoveOneRoom() {
        let floor = openFloor(start: SignalPoint(x: 2, y: 2), exit: SignalPoint(x: 0, y: 5),
                              sweeper: SignalPoint(x: 2, y: 5), mark: SignalPoint(x: 4, y: 4))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 2, y: 2), floorIndex: 1,
                              resonance: 0, marks: 0, steps: 0, logLine: "")
        game.move(0, -1)
        let d = SignalPath.distance(from: game.floor.sweeper, to: game.player, floor: game.floor)
        XCTAssertEqual(d, 2)
    }

    func testLoudNoiseMakesItMoveTwoRooms() {
        let floor = openFloor(start: SignalPoint(x: 2, y: 2), exit: SignalPoint(x: 0, y: 5),
                              sweeper: SignalPoint(x: 2, y: 5), mark: SignalPoint(x: 4, y: 4))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 2, y: 2), floorIndex: 1,
                              resonance: SignalRules.loudThreshold, marks: 0, steps: 0, logLine: "")
        game.move(0, -1)
        let d = SignalPath.distance(from: game.floor.sweeper, to: game.player, floor: game.floor)
        XCTAssertEqual(d, 1)
    }

    func testSweeperEnteringTheRoomEndsTheRun() {
        let floor = openFloor(start: SignalPoint(x: 2, y: 2), exit: SignalPoint(x: 0, y: 5),
                              sweeper: SignalPoint(x: 2, y: 3), mark: SignalPoint(x: 5, y: 5))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 2, y: 2), floorIndex: 4,
                              resonance: 1, marks: 2, steps: 9, logLine: "")
        game.move(0, -1)
        XCTAssertTrue(game.runEnded)
        XCTAssertTrue(game.caught)
        XCTAssertEqual(game.verdict, .erased)
    }

    func testReportBlocksFurtherMovement() {
        let game = SignalGame(fixture: openFloor(start: SignalPoint(x: 0, y: 0), exit: SignalPoint(x: 1, y: 0),
                                                   sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 3, y: 3)),
                               player: SignalPoint(x: 0, y: 0), floorIndex: 12, resonance: 0, marks: 5, steps: 20,
                               phase: .report, verdict: .bottom, logLine: "END")
        game.move(1, 0)
        XCTAssertEqual(game.player, SignalPoint(x: 0, y: 0))
        XCTAssertEqual(game.steps, 20)
    }

    // MARK: Marks & descent

    func testSoundMarkQuietsAndCounts() {
        let floor = openFloor(start: SignalPoint(x: 1, y: 1), exit: SignalPoint(x: 5, y: 5),
                              sweeper: SignalPoint(x: 5, y: 0), mark: SignalPoint(x: 2, y: 1))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 1, y: 1), floorIndex: 2,
                              resonance: 6, marks: 0, steps: 4, logLine: "")
        game.move(1, 0)
        XCTAssertEqual(game.marks, 1)
        XCTAssertEqual(game.resonance, 6 + SignalRules.noisePerStep - SignalRules.markQuiet)
        XCTAssertTrue(game.markTaken)
    }

    func testExitDescendsToTheNextFloor() {
        let floor = openFloor(start: SignalPoint(x: 1, y: 1), exit: SignalPoint(x: 2, y: 1),
                              sweeper: SignalPoint(x: 5, y: 0), mark: SignalPoint(x: 0, y: 5))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 1, y: 1), floorIndex: 2,
                              resonance: 2, marks: 1, steps: 6, logLine: "")
        game.move(1, 0)
        XCTAssertEqual(game.floorIndex, 3)
        XCTAssertNotEqual(game.player, SignalPoint(x: 2, y: 1))
        XCTAssertEqual(game.steps, 0)
    }

    func testTwelfthFloorEndsTheDescent() {
        let floor = openFloor(start: SignalPoint(x: 1, y: 1), exit: SignalPoint(x: 2, y: 1),
                              sweeper: SignalPoint(x: 5, y: 0), mark: SignalPoint(x: 0, y: 5))
        let game = SignalGame(fixture: floor, player: SignalPoint(x: 1, y: 1), floorIndex: 11,
                              resonance: 0, marks: 7, steps: 3, logLine: "")
        game.move(1, 0)
        XCTAssertTrue(game.runEnded)
        XCTAssertEqual(game.verdict, .bottom)
    }

    func testAbandonFilesTheRun() {
        let game = SignalGame(fixture: openFloor(start: SignalPoint(x: 0, y: 0), exit: SignalPoint(x: 5, y: 5),
                                                  sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 2, y: 2)),
                              player: SignalPoint(x: 0, y: 0), floorIndex: 9, resonance: 1, marks: 3, steps: 12,
                              logLine: "")
        game.abandon()
        XCTAssertTrue(game.runEnded)
        XCTAssertEqual(game.verdict, .bottom)
    }

    func testAbandonEarlyIsErased() {
        let game = SignalGame(fixture: openFloor(start: SignalPoint(x: 0, y: 0), exit: SignalPoint(x: 5, y: 5),
                                                  sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 2, y: 2)),
                              player: SignalPoint(x: 0, y: 0), floorIndex: 2, resonance: 1, marks: 0, steps: 3,
                              logLine: "")
        game.abandon()
        XCTAssertEqual(game.verdict, .erased)
    }

    // MARK: Scoring

    func testHearingBands() {
        XCTAssertEqual(SignalGame.band(from: 0), .onYou)
        XCTAssertEqual(SignalGame.band(from: SignalRules.nearBand), .onYou)
        XCTAssertEqual(SignalGame.band(from: SignalRules.nearBand + 1), .near)
        XCTAssertEqual(SignalGame.band(from: SignalRules.farBand), .near)
        XCTAssertEqual(SignalGame.band(from: SignalRules.farBand + 1), .distant)
    }

    func testScoreFormula() {
        let game = SignalGame(fixture: openFloor(start: SignalPoint(x: 0, y: 0), exit: SignalPoint(x: 5, y: 5),
                                                  sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 2, y: 2)),
                              player: SignalPoint(x: 0, y: 0), floorIndex: 6, resonance: 5, marks: 4, steps: 30,
                              logLine: "")
        XCTAssertEqual(game.score, 6 * 30 + 4 * 10 - 5 * 2)
    }

    func testScoreNeverGoesNegative() {
        let game = SignalGame(fixture: openFloor(start: SignalPoint(x: 0, y: 0), exit: SignalPoint(x: 5, y: 5),
                                                  sweeper: SignalPoint(x: 5, y: 5), mark: SignalPoint(x: 2, y: 2)),
                              player: SignalPoint(x: 0, y: 0), floorIndex: 0, resonance: 9, marks: 0, steps: 9,
                              logLine: "")
        XCTAssertGreaterThanOrEqual(game.score, 0)
    }

    func testDayKeyShape() {
        let key = SignalGame.todayKey()
        XCTAssertEqual(key.count, 10)
        XCTAssertEqual(key.filter { $0 == "-" }.count, 2)
    }

    func testPreviewFixturesAreConsistent() {
        XCTAssertEqual(SignalGame.previewDark().floorIndex, 3)
        XCTAssertTrue(SignalGame.previewReport().runEnded)
        XCTAssertEqual(SignalGame.previewReport().verdict, .bottom)
        XCTAssertTrue(SignalGame.previewErased().runEnded)
        XCTAssertEqual(SignalGame.previewErased().verdict, .erased)
    }
}

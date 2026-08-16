//
//  PresetStoreTests.swift
//  HORUS ARM
//
//  Preset validation, ordering and persistence.
//

import XCTest
@testable import HorusArm

final class PresetStoreTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "horus.tests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
    }

    private func makeStore() -> PresetStore {
        PresetStore(defaults: defaults)
    }

    // MARK: - Built-in preset

    func testBuiltInHomeIsAlwaysFirstAndIsTheHomePose() {
        let store = makeStore()
        XCTAssertEqual(store.allPresets.first?.id, ArmPreset.builtInHomeID)
        XCTAssertEqual(store.allPresets.first?.pose, ArmPose.home)
        XCTAssertTrue(store.allPresets.first?.isBuiltIn == true)
    }

    func testBuiltInHomeCannotBeRenamedOverwrittenOrDeleted() {
        let store = makeStore()
        let home = ArmPreset.builtInHome
        XCTAssertFalse(store.rename(home, to: "Nope"))
        XCTAssertFalse(store.overwrite(home, with: ArmPose(base: 20, shoulder: 30, elbow: 40, gripper: 50)))
        XCTAssertFalse(store.delete(home))
        XCTAssertEqual(store.allPresets.first?.pose, ArmPose.home)
    }

    // MARK: - Validation

    func testNameValidation() {
        XCTAssertEqual(ArmPreset.validatedName("  Pick up  "), "Pick up")
        XCTAssertNil(ArmPreset.validatedName(""))
        XCTAssertNil(ArmPreset.validatedName("   "))
        XCTAssertNil(ArmPreset.validatedName("\n\t"))
        XCTAssertNil(ArmPreset.validatedName(String(repeating: "ط", count: ArmPreset.maximumNameLength + 1)))
        XCTAssertNotNil(ArmPreset.validatedName(String(repeating: "ط", count: ArmPreset.maximumNameLength)))
    }

    func testSavingRejectsInvalidNames() {
        let store = makeStore()
        XCTAssertFalse(store.save(name: "   ", pose: .home))
        XCTAssertFalse(store.save(name: "", pose: .home))
        XCTAssertTrue(store.customPresets.isEmpty)
    }

    func testSavedPoseIsClampedToSafeLimits() {
        let store = makeStore()
        XCTAssertTrue(store.save(name: "Unsafe",
                                 pose: ArmPose(base: 999, shoulder: -10, elbow: 999, gripper: 999)))
        XCTAssertEqual(store.customPresets.first?.pose,
                       ArmPose(base: 170, shoulder: 25, elbow: 165, gripper: 90))
    }

    func testCapacityLimit() {
        let store = makeStore()
        for index in 0..<ArmPreset.maximumCustomPresets {
            XCTAssertTrue(store.save(name: "P\(index)", pose: .home))
        }
        XCTAssertFalse(store.canAddMore)
        XCTAssertFalse(store.save(name: "One too many", pose: .home))
        XCTAssertEqual(store.customPresets.count, ArmPreset.maximumCustomPresets)
    }

    // MARK: - Mutations

    func testRenameOverwriteAndDelete() throws {
        let store = makeStore()
        XCTAssertTrue(store.save(name: "Pick", pose: .home))
        let preset = try XCTUnwrap(store.customPresets.first)

        XCTAssertTrue(store.rename(preset, to: "  Place  "))
        XCTAssertEqual(store.customPresets.first?.name, "Place")
        XCTAssertFalse(store.rename(preset, to: " "))
        XCTAssertEqual(store.customPresets.first?.name, "Place")

        let newPose = ArmPose(base: 120, shoulder: 60, elbow: 100, gripper: 30)
        XCTAssertTrue(store.overwrite(preset, with: newPose))
        XCTAssertEqual(store.customPresets.first?.pose, newPose)

        XCTAssertTrue(store.delete(preset))
        XCTAssertTrue(store.customPresets.isEmpty)
    }

    func testReorderingIsPersisted() {
        let store = makeStore()
        for name in ["A", "B", "C"] { XCTAssertTrue(store.save(name: name, pose: .home)) }
        store.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(store.customPresets.map(\.name), ["C", "A", "B"])

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.customPresets.map(\.name), ["C", "A", "B"])
    }

    func testDeleteAtOffsets() {
        let store = makeStore()
        for name in ["A", "B", "C"] { XCTAssertTrue(store.save(name: name, pose: .home)) }
        store.delete(atOffsets: IndexSet(integer: 1))
        XCTAssertEqual(store.customPresets.map(\.name), ["A", "C"])
    }

    // MARK: - Persistence

    func testPresetsSurviveAReload() {
        let store = makeStore()
        let pose = ArmPose(base: 45, shoulder: 100, elbow: 30, gripper: 80)
        XCTAssertTrue(store.save(name: "Shelf", pose: pose))

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.customPresets.count, 1)
        XCTAssertEqual(reloaded.customPresets.first?.name, "Shelf")
        XCTAssertEqual(reloaded.customPresets.first?.pose, pose)
    }

    /// Anything read back from disk is re-validated, so hand-edited storage can
    /// never drive the arm outside its safe envelope.
    func testStoredDataIsRevalidatedOnLoad() throws {
        let tampered = [
            ArmPreset(name: "Unsafe", pose: ArmPose(base: 900, shoulder: 900, elbow: 900, gripper: 900)),
            ArmPreset(name: "   ", pose: .home),
            ArmPreset(name: "Fine", pose: .home)
        ]
        defaults.set(try JSONEncoder().encode(tampered), forKey: PresetStore.storageKey)

        let store = makeStore()
        XCTAssertEqual(store.customPresets.count, 2, "The blank-named preset must be dropped")
        XCTAssertEqual(store.customPresets.first?.pose,
                       ArmPose(base: 170, shoulder: 150, elbow: 165, gripper: 90))
        XCTAssertEqual(store.customPresets.last?.name, "Fine")
    }

    func testCorruptStorageIsIgnored() {
        defaults.set(Data("not json".utf8), forKey: PresetStore.storageKey)
        let store = makeStore()
        XCTAssertTrue(store.customPresets.isEmpty)
        XCTAssertEqual(store.allPresets.count, 1)
    }

    /// A preset can only ever produce one safe ALL: command.
    func testPresetProducesASingleSafeCommand() {
        let preset = ArmPreset(name: "Reach", pose: ArmPose(base: 200, shoulder: 10, elbow: 90, gripper: 55))
        let command = ArmCommand.all(preset.pose)
        XCTAssertEqual(command.body, "ALL:170,25,90,55")
        XCTAssertEqual(command.line.filter { $0 == "\n" }.count, 1)
    }
}

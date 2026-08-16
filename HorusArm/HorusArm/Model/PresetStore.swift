//
//  PresetStore.swift
//  HORUS ARM
//
//  Locally stored poses. Nothing leaves the device: presets are JSON encoded
//  into UserDefaults. The built-in Home pose is always present, always first,
//  and can neither be renamed nor deleted.
//

import Foundation
import Combine

struct ArmPreset: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var pose: ArmPose
    var isBuiltIn: Bool

    init(id: UUID = UUID(), name: String, pose: ArmPose, isBuiltIn: Bool = false) {
        self.id = id
        self.name = name
        self.pose = pose
        self.isBuiltIn = isBuiltIn
    }

    /// Longest accepted preset name.
    static let maximumNameLength = 24
    /// Most custom presets a user may store.
    static let maximumCustomPresets = 24

    /// Stable identifier of the built-in Home preset.
    static let builtInHomeID = UUID(uuidString: "486F5255-5300-4841-524D-484F4D450001")!

    /// The built-in Home pose. Its name is resolved from the localization
    /// table at display time, so the stored name is only a fallback.
    static let builtInHome = ArmPreset(id: ArmPreset.builtInHomeID,
                                       name: "HOME",
                                       pose: .home,
                                       isBuiltIn: true)

    /// Trims and validates a user supplied name.
    /// - Returns: the cleaned name, or `nil` when it is empty or too long.
    static func validatedName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.count <= maximumNameLength else { return nil }
        return trimmed
    }
}

final class PresetStore: ObservableObject {
    static let storageKey = "horus.presets.v1"

    @Published private(set) var customPresets: [ArmPreset] = []

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        customPresets = PresetStore.load(from: defaults)
    }

    /// Built-in Home first, then the user's poses in their chosen order.
    var allPresets: [ArmPreset] { [ArmPreset.builtInHome] + customPresets }

    var canAddMore: Bool { customPresets.count < ArmPreset.maximumCustomPresets }

    // MARK: - Mutations

    /// Stores a new pose. Returns `false` when the name or capacity is invalid.
    @discardableResult
    func save(name rawName: String, pose: ArmPose) -> Bool {
        guard canAddMore, let name = ArmPreset.validatedName(rawName) else { return false }
        customPresets.append(ArmPreset(name: name, pose: pose.clamped))
        persist()
        return true
    }

    @discardableResult
    func rename(_ preset: ArmPreset, to rawName: String) -> Bool {
        guard !preset.isBuiltIn,
              let name = ArmPreset.validatedName(rawName),
              let index = customPresets.firstIndex(where: { $0.id == preset.id }) else { return false }
        customPresets[index].name = name
        persist()
        return true
    }

    /// Replaces a stored pose with the current arm pose.
    @discardableResult
    func overwrite(_ preset: ArmPreset, with pose: ArmPose) -> Bool {
        guard !preset.isBuiltIn,
              let index = customPresets.firstIndex(where: { $0.id == preset.id }) else { return false }
        customPresets[index].pose = pose.clamped
        persist()
        return true
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        customPresets.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    func delete(atOffsets offsets: IndexSet) {
        customPresets.remove(atOffsets: offsets)
        persist()
    }

    @discardableResult
    func delete(_ preset: ArmPreset) -> Bool {
        guard !preset.isBuiltIn,
              let index = customPresets.firstIndex(where: { $0.id == preset.id }) else { return false }
        customPresets.remove(at: index)
        persist()
        return true
    }

    // MARK: - Storage

    private func persist() {
        guard let data = try? JSONEncoder().encode(customPresets) else { return }
        defaults.set(data, forKey: PresetStore.storageKey)
    }

    private static func load(from defaults: UserDefaults) -> [ArmPreset] {
        guard let data = defaults.data(forKey: storageKey),
              let stored = try? JSONDecoder().decode([ArmPreset].self, from: data) else { return [] }
        // Anything read back from disk is re-validated: names are trimmed and
        // poses are clamped so an edited plist can never drive the arm outside
        // its safe envelope.
        return stored.prefix(ArmPreset.maximumCustomPresets).compactMap { preset in
            guard !preset.isBuiltIn, let name = ArmPreset.validatedName(preset.name) else { return nil }
            return ArmPreset(id: preset.id, name: name, pose: preset.pose.clamped)
        }
    }
}

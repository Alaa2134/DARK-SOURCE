//
//  PresetsView.swift
//  HORUS ARM
//
//  Locally stored poses: save, rename, overwrite, reorder, delete — and run,
//  always behind a confirmation.
//

import SwiftUI

struct PresetsView: View {
    @EnvironmentObject private var store: PresetStore
    @EnvironmentObject private var controller: ArmController
    @EnvironmentObject private var loc: LocalizationManager

    @Environment(\.dismiss) private var dismiss

    @State private var presetToRun: ArmPreset?
    @State private var presetToRename: ArmPreset?
    @State private var isSaving = false
    @State private var nameField = ""
    @State private var validationMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                HorusPalette.backgroundGradient.ignoresSafeArea()

                List {
                    currentPoseSection
                    builtInSection
                    customSection
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle(loc.t("presets"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(loc.t("action_done")) { dismiss() }
                        .foregroundStyle(HorusPalette.gold)
                }
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                        .foregroundStyle(HorusPalette.gold)
                }
            }
        }
        .tint(HorusPalette.gold)
        .confirmationDialog(loc.t("confirm_preset_title"),
                            isPresented: runDialogBinding,
                            titleVisibility: .visible,
                            presenting: presetToRun) { preset in
            Button(loc.t("action_run"), role: .destructive) {
                controller.apply(preset: preset)
                dismiss()
            }
            Button(loc.t("action_cancel"), role: .cancel) { }
        } message: { preset in
            Text("\(displayName(preset)) — \(poseSummary(preset.pose))")
        }
        .alert(loc.t("preset_save_title"), isPresented: $isSaving) {
            TextField(loc.t("preset_name_placeholder"), text: $nameField)
            Button(loc.t("action_save")) { commitSave() }
            Button(loc.t("action_cancel"), role: .cancel) { nameField = "" }
        } message: {
            Text(poseSummary(controller.pose))
        }
        .alert(loc.t("preset_rename_title"), isPresented: renameDialogBinding) {
            TextField(loc.t("preset_name_placeholder"), text: $nameField)
            Button(loc.t("action_save")) { commitRename() }
            Button(loc.t("action_cancel"), role: .cancel) { nameField = "" }
        }
        .alert(loc.t("preset_invalid_title"),
               isPresented: Binding(get: { validationMessage != nil },
                                    set: { if !$0 { validationMessage = nil } })) {
            Button(loc.t("action_done"), role: .cancel) { validationMessage = nil }
        } message: {
            Text(validationMessage ?? "")
        }
    }

    // MARK: - Sections

    private var currentPoseSection: some View {
        Section {
            VStack(alignment: .leading, spacing: HorusSpacing.xs) {
                Text(poseSummary(controller.pose))
                    .font(HorusTypography.mono)
                    .foregroundStyle(HorusPalette.textPrimary)

                Button {
                    nameField = ""
                    isSaving = true
                } label: {
                    Label(loc.t("preset_save_current"), systemImage: "plus.circle.fill")
                }
                .buttonStyle(HorusActionButtonStyle(tint: HorusPalette.gold))
                .disabled(!store.canAddMore)
            }
            .listRowBackground(HorusPalette.slate)
        } header: {
            Text(loc.t("preset_current_pose"))
                .foregroundStyle(HorusPalette.textSecondary)
        } footer: {
            if !store.canAddMore {
                Text(loc.t("preset_limit_reached"))
                    .foregroundStyle(HorusPalette.warning)
            }
        }
    }

    private var builtInSection: some View {
        Section {
            row(for: ArmPreset.builtInHome)
                .listRowBackground(HorusPalette.slate)
        } header: {
            Text(loc.t("preset_builtin"))
                .foregroundStyle(HorusPalette.textSecondary)
        }
    }

    private var customSection: some View {
        Section {
            if store.customPresets.isEmpty {
                Text(loc.t("preset_empty"))
                    .font(.footnote)
                    .foregroundStyle(HorusPalette.textSecondary)
                    .listRowBackground(HorusPalette.slate)
            } else {
                ForEach(store.customPresets) { preset in
                    row(for: preset)
                        .listRowBackground(HorusPalette.slate)
                        .contextMenu {
                            Button {
                                presetToRename = preset
                                nameField = preset.name
                            } label: {
                                Label(loc.t("action_rename"), systemImage: "pencil")
                            }
                            Button {
                                store.overwrite(preset, with: controller.pose)
                                Haptics.light()
                            } label: {
                                Label(loc.t("action_overwrite"), systemImage: "arrow.triangle.2.circlepath")
                            }
                            Button(role: .destructive) {
                                store.delete(preset)
                            } label: {
                                Label(loc.t("action_delete"), systemImage: "trash")
                            }
                        }
                }
                .onMove { source, destination in
                    store.move(fromOffsets: source, toOffset: destination)
                }
                .onDelete { offsets in
                    store.delete(atOffsets: offsets)
                }
            }
        } header: {
            Text(loc.t("preset_custom"))
                .foregroundStyle(HorusPalette.textSecondary)
        } footer: {
            Text(loc.t("preset_footer"))
                .foregroundStyle(HorusPalette.textSecondary)
        }
    }

    private func row(for preset: ArmPreset) -> some View {
        Button {
            presetToRun = preset
        } label: {
            HStack(spacing: HorusSpacing.sm) {
                Image(systemName: preset.isBuiltIn ? "house.fill" : "square.stack.3d.up.fill")
                    .foregroundStyle(HorusPalette.gold)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName(preset))
                        .font(.body.weight(.medium))
                        .foregroundStyle(HorusPalette.textPrimary)
                    Text(poseSummary(preset.pose))
                        .font(HorusTypography.mono)
                        .foregroundStyle(HorusPalette.textSecondary)
                }

                Spacer(minLength: 0)

                Image(systemName: "play.circle.fill")
                    .foregroundStyle(controller.canControl ? HorusPalette.cyan : HorusPalette.textSecondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!controller.canControl)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(displayName(preset))
        .accessibilityValue(poseSummary(preset.pose))
        .accessibilityHint(loc.t("preset_run_hint"))
    }

    // MARK: - Helpers

    private var runDialogBinding: Binding<Bool> {
        Binding(get: { presetToRun != nil }, set: { if !$0 { presetToRun = nil } })
    }

    private var renameDialogBinding: Binding<Bool> {
        Binding(get: { presetToRename != nil }, set: { if !$0 { presetToRename = nil } })
    }

    private func displayName(_ preset: ArmPreset) -> String {
        preset.isBuiltIn ? loc.t("preset_home") : preset.name
    }

    private func poseSummary(_ pose: ArmPose) -> String {
        loc.ltr("\(pose.base), \(pose.shoulder), \(pose.elbow), \(pose.gripper)")
    }

    private func commitSave() {
        let name = nameField
        nameField = ""
        guard store.save(name: name, pose: controller.pose) else {
            validationMessage = loc.t("preset_invalid_message")
            return
        }
        Haptics.light()
    }

    private func commitRename() {
        guard let preset = presetToRename else { return }
        let name = nameField
        nameField = ""
        presetToRename = nil
        guard store.rename(preset, to: name) else {
            validationMessage = loc.t("preset_invalid_message")
            return
        }
        Haptics.light()
    }
}

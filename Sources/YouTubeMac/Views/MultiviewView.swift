import AppKit
import SwiftUI
import YouTubeMacCore

/// Forces a dark HUD `NSAppearance` onto the `NSPopover`'s backing `NSWindow` so SwiftUI `.popover`
/// media overlays stay crisp and legible in both Day (Light) and Night (Dark) window appearances.
struct DarkPopoverAppearanceSyncView: NSViewRepresentable {
    func makeNSView(context: Context) -> DarkPopoverAppearanceHostNSView {
        DarkPopoverAppearanceHostNSView()
    }

    func updateNSView(_ nsView: DarkPopoverAppearanceHostNSView, context: Context) {
        nsView.syncWindowAppearance()
    }
}

@MainActor
final class DarkPopoverAppearanceHostNSView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        syncWindowAppearance()
    }

    func syncWindowAppearance() {
        guard let window else { return }
        if window.appearance?.name != .darkAqua {
            window.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// Compact macOS 26/27 Liquid Glass control bar for Native Multiview (2-Up / 3-Up / 2×2 Quad-Box).
struct MultiviewControlBar: View {
    @Bindable var controller: AppController
    @State private var isSavePresetPopoverPresented = false
    @State private var newPresetName = ""
    @State private var isAddScreenPopoverPresented = false

    private var availableTabsToAdd: [BrowserTab] {
        controller.tabs.filter { !controller.multiviewTabIDs.contains($0.id) }
    }

    private var streamCountLabel: String {
        let count = controller.multiviewTabs.count
        return count == 4 ? "Quad-Box" : "\(count) Streams"
    }

    var body: some View {
        LiquidGlassGroup(spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                // Active Multiview indicator + count (or Back to Grid pill when Soloed)
                if controller.isMultiviewSoloActive {
                    Button {
                        controller.exitMultiviewSolo()
                    } label: {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                            Text("Back to Grid")
                                .font(AppFont.callout(weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.lg)
                        .frame(height: 28)
                        .background(AppleTheme.accentFill, in: Capsule(style: .continuous))
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Return to Multiview Grid (Esc / ⌘⌥Z)")
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                                .foregroundStyle(AppleTheme.accentText)
                            Text(streamCountLabel)
                                .font(AppFont.callout(weight: .semibold, tabular: true))
                                .foregroundStyle(.primary)
                        }
                        .fixedSize()
                        .padding(.horizontal, AppSpacing.lg)

                        HStack(spacing: AppSpacing.xs) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                                .foregroundStyle(AppleTheme.accentText)
                            Text("\(controller.multiviewTabs.count)")
                                .font(AppFont.callout(weight: .semibold, tabular: true))
                                .foregroundStyle(.primary)
                        }
                        .fixedSize()
                        .padding(.horizontal, AppSpacing.md)
                    }
                    .frame(height: 28)
                    .appleGlass(in: Capsule(style: .continuous), tint: AppleTheme.accentText.opacity(0.14))
                }

                // Layout mode segmented capsule (Grid / Spotlight / Stacked)
                HStack(spacing: AppSpacing.xxs) {
                    ForEach(MultiviewLayoutMode.allCases) { mode in
                        let isSelected = controller.multiviewLayoutMode == mode
                        Button {
                            controller.setMultiviewLayoutMode(mode)
                        } label: {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: AppSpacing.xs) {
                                    Image(systemName: mode.systemImage)
                                        .font(AppIconFont.sm(weight: .semibold))
                                    Text(mode.title)
                                        .font(AppFont.caption(weight: isSelected ? .semibold : .medium))
                                }
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)

                                Image(systemName: mode.systemImage)
                                    .font(AppIconFont.sm(weight: .semibold))
                                    .fixedSize()
                                    .padding(.horizontal, AppSpacing.md)
                            }
                            .foregroundStyle(isSelected ? AppleTheme.accentText : Color.primary.opacity(0.80))
                            .frame(height: 24)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? AppleTheme.accentText.opacity(0.16) : .clear)
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Multiview \(mode.title) Layout (⌘⌥G)")
                    }
                }
                .padding(.horizontal, AppSpacing.xxs)
                .frame(height: 28)
                .appleGlass(in: Capsule(style: .continuous), interactive: true)

                Spacer(minLength: AppSpacing.md)

                // Responsive audio hint (degrades gracefully at narrow Split Screen widths with zero mid-word truncation)
                ViewThatFits(in: .horizontal) {
                    Text("Click any stream or press ⌘⌥1–\(controller.multiviewTabs.count) for audio")
                        .font(AppFont.caption(weight: .medium, tabular: true))
                        .foregroundStyle(AppleTheme.textSecondary)
                        .fixedSize()

                    Text("⌘⌥1–\(controller.multiviewTabs.count) audio")
                        .font(AppFont.caption(weight: .medium, tabular: true))
                        .foregroundStyle(AppleTheme.textSecondary)
                        .fixedSize()

                    EmptyView()
                }
                .layoutPriority(-1)

                // Trailing action capsule: Reset Mix (when custom), Save Layout, Add Stream, Mute All, Exit Single View
                HStack(spacing: AppSpacing.sm) {
                    if controller.hasCustomMultiviewMix {
                        Button {
                            controller.resetMultiviewMixer()
                        } label: {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: AppSpacing.xs) {
                                    Image(systemName: "arrow.counterclockwise")
                                        .font(AppIconFont.sm(weight: .semibold))
                                    Text("Reset Mix")
                                        .font(AppFont.caption(weight: .semibold))
                                }
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)

                                HStack(spacing: AppSpacing.xs) {
                                    Image(systemName: "arrow.counterclockwise")
                                        .font(AppIconFont.sm(weight: .semibold))
                                    Text("Reset")
                                        .font(AppFont.caption(weight: .semibold))
                                }
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)

                                Image(systemName: "arrow.counterclockwise")
                                    .font(AppIconFont.sm(weight: .semibold))
                                    .fixedSize()
                                    .padding(.horizontal, AppSpacing.md)
                            }
                            .foregroundStyle(AppleTheme.accentText)
                            .frame(height: 28)
                            .appleGlass(
                                in: Capsule(style: .continuous),
                                tint: AppleTheme.accentText.opacity(0.14),
                                interactive: true
                            )
                            .contentShape(Capsule(style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Reset Multiview Audio Mixer")
                    }

                    savePresetButton

                    workspacesMenu

                    Button {
                        controller.masterTogglePlayPauseAllMultiviewTiles()
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "playpause.fill")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Play/Pause")
                                    .font(AppFont.caption(weight: .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "playpause.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Master Play / Pause All Multiview Streams")

                    Button {
                        controller.syncAllMultiviewTilesToLive()
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Sync All")
                                    .font(AppFont.caption(weight: .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Sync All Streams to Live Edge")

                    Button {
                        if controller.multiviewOffsetLockEnabled {
                            controller.setMultiviewOffsetLock(false)
                        } else {
                            controller.lockCurrentMultiviewOffsets()
                        }
                    } label: {
                        let locked = controller.multiviewOffsetLockEnabled
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: locked ? "lock.fill" : "lock.open")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Lock Offsets")
                                    .font(AppFont.caption(weight: locked ? .semibold : .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: locked ? "lock.fill" : "lock.open")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(locked ? AppleTheme.accentText : Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(
                            in: Capsule(style: .continuous),
                            tint: locked ? AppleTheme.accentText.opacity(0.16) : nil,
                            interactive: true
                        )
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(controller.multiviewOffsetLockEnabled ? "Unlock Watch-Along Offsets" : "Lock Current Watch-Along Offsets")

                    Menu {
                        Button("Play / Pause All") {
                            controller.masterTogglePlayPauseAllMultiviewTiles()
                        }
                        Button(controller.multiviewOffsetLockEnabled ? "Unlock Watch-Along Offsets" : "Lock Watch-Along Offsets") {
                            if controller.multiviewOffsetLockEnabled {
                                controller.setMultiviewOffsetLock(false)
                            } else {
                                controller.lockCurrentMultiviewOffsets()
                            }
                        }
                        Divider()
                        Button("Nudge All −5s") {
                            controller.masterNudgeAllMultiviewTiles(by: -5)
                        }
                        Button("Nudge All +5s") {
                            controller.masterNudgeAllMultiviewTiles(by: 5)
                        }
                        Divider()
                        Button("Reset Offsets") {
                            controller.resetMultiviewSyncOffsets()
                        }
                        .disabled(controller.multiviewSyncOffsetsByTabID.isEmpty && !controller.multiviewOffsetLockEnabled)
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "clock.arrow.2.circlepath")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Nudge")
                                    .font(AppFont.caption(weight: .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "clock.arrow.2.circlepath")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Master Watch-Along Controls (Nudge All −5s / +5s, Lock & Reset Offsets)")

                    Button {
                        controller.toggleMultiviewAutoSync()
                    } label: {
                        let autoSyncOn = controller.isMultiviewAutoSyncEnabled
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: autoSyncOn ? "waveform.path.ecg.rectangle.fill" : "waveform.path.ecg.rectangle")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Auto-Sync")
                                    .font(AppFont.caption(weight: autoSyncOn ? .semibold : .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: autoSyncOn ? "waveform.path.ecg.rectangle.fill" : "waveform.path.ecg.rectangle")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(autoSyncOn ? AppleTheme.accentText : Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(
                            in: Capsule(style: .continuous),
                            tint: autoSyncOn ? AppleTheme.accentText.opacity(0.16) : nil,
                            interactive: true
                        )
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(controller.isMultiviewAutoSyncEnabled ? "Disable Multiview Auto-Sync" : "Enable Soft Rate Auto-Sync")

                    smartAudioFocusButton

                    Menu {
                        Button("Copy Multiview Link") {
                            _ = controller.copyMultiviewShareLink()
                        }
                        Button("Copy Watch-Party Sync Link") {
                            _ = controller.copyWatchPartySyncLink()
                        }
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Share")
                                    .font(AppFont.caption(weight: .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "square.and.arrow.up")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Copy Multiview Link or Watch-Party Sync Link")

                    addStreamMenu

                    audioDuckMixMenu

                    Button {
                        controller.muteAllMultiviewTiles()
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "speaker.slash.fill")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Mute All")
                                    .font(AppFont.caption(weight: .medium))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "speaker.slash.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(Color.primary.opacity(0.86))
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Mute All Multiview Streams")

                    Button {
                        controller.exitMultiview()
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "rectangle.fill")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Single View")
                                    .font(AppFont.caption(weight: .semibold))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.lg)

                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "rectangle.fill")
                                    .font(AppIconFont.sm(weight: .semibold))
                                Text("Exit")
                                    .font(AppFont.caption(weight: .semibold))
                            }
                            .fixedSize()
                            .padding(.horizontal, AppSpacing.md)

                            Image(systemName: "rectangle.fill")
                                .font(AppIconFont.sm(weight: .semibold))
                                .fixedSize()
                                .padding(.horizontal, AppSpacing.md)
                        }
                        .foregroundStyle(.primary)
                        .frame(height: 28)
                        .appleGlass(in: Capsule(style: .continuous), interactive: true)
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Exit Multiview (⌘⇧G)")
                }
            }
            .padding(.horizontal, AppSpacing.lg)
        }
        .frame(height: 36)
        .background(AppleTheme.canvasColor, ignoresSafeAreaEdges: [])
        .youtubeURLDropTarget(controller: controller, allowCompanionURLs: true)
    }

    @ViewBuilder
    private var savePresetButton: some View {
        Button {
            newPresetName = defaultPresetName()
            isSavePresetPopoverPresented = true
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "bookmark.badge.plus")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Save")
                        .font(AppFont.caption(weight: .medium))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                Image(systemName: "bookmark.badge.plus")
                    .font(AppIconFont.sm(weight: .semibold))
                    .fixedSize()
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(Color.primary.opacity(0.86))
            .frame(height: 28)
            .appleGlass(in: Capsule(style: .continuous), interactive: true)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Save Current Multiview Grid as Preset")
        .popover(isPresented: $isSavePresetPopoverPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                Text("Save Multiview Preset")
                    .font(AppFont.body(weight: .semibold))

                TextField("e.g. NFL Sunday Quad", text: $newPresetName)
                    .textFieldStyle(.roundedBorder)
                    .font(AppFont.body)
                    .frame(width: 220)
                    .onSubmit {
                        commitSavePreset()
                    }

                HStack {
                    Spacer()
                    Button("Cancel") {
                        isSavePresetPopoverPresented = false
                    }
                    .font(AppFont.callout(weight: .medium))
                    Button("Save Preset") {
                        commitSavePreset()
                    }
                    .font(AppFont.callout(weight: .semibold))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(AppSpacing.lg)
            .environment(\.font, AppFont.body)
        }
    }

    private func defaultPresetName() -> String {
        let count = controller.multiviewTabs.count
        return count == 4 ? "Quad-Box Preset" : "\(count)-Stream Multiview"
    }

    private func commitSavePreset() {
        controller.saveCurrentMultiviewAsPreset(name: newPresetName)
        isSavePresetPopoverPresented = false
    }

    @ViewBuilder
    private var workspacesMenu: some View {
        let savedWorkspaces = controller.coordinator?.settings.savedWorkspaces ?? []
        Menu {
            Button("Save Sports Wall…") {
                controller.coordinator?.promptSaveCurrentWorkspace()
            }
            .disabled(controller.hasLiveFullscreenTab)

            if !savedWorkspaces.isEmpty {
                Divider()

                ForEach(savedWorkspaces) { workspace in
                    Button("\(workspace.name) (Windows: \(workspace.windows.count))") {
                        _ = controller.coordinator?.launchWorkspace(id: workspace.id)
                    }
                    .disabled(controller.hasLiveFullscreenTab)
                }
            }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "rectangle.3.group")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Walls")
                        .font(AppFont.caption(weight: .medium))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                Image(systemName: "rectangle.3.group")
                    .font(AppIconFont.sm(weight: .semibold))
                    .fixedSize()
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(Color.primary.opacity(0.86))
            .frame(height: 28)
            .appleGlass(in: Capsule(style: .continuous), interactive: true)
            .contentShape(Capsule(style: .continuous))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Multi-Display Sports Wall Workspaces")
    }

    @ViewBuilder
    private var smartAudioFocusButton: some View {
        let isOn = controller.coordinator?.settings.smartAudioFocusEnabled ?? false
        Button {
            _ = controller.coordinator?.toggleSmartAudioFocus()
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "waveform.badge.magnifyingglass")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Auto-Focus")
                        .font(AppFont.caption(weight: isOn ? .semibold : .medium))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "waveform.badge.magnifyingglass")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text("Auto")
                        .font(AppFont.caption(weight: isOn ? .semibold : .medium))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                Image(systemName: "waveform.badge.magnifyingglass")
                    .font(AppIconFont.sm(weight: .semibold))
                    .fixedSize()
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(isOn ? AppleTheme.accentText : Color.primary.opacity(0.86))
            .frame(height: 28)
            .appleGlass(
                in: Capsule(style: .continuous),
                tint: isOn ? AppleTheme.accentText.opacity(0.16) : nil,
                interactive: true
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Smart Sports Audio Auto-Focus")
        .accessibilityValue(isOn ? "On" : "Off")
        .help(smartAudioFocusHelpText(isOn: isOn))
    }

    private func smartAudioFocusHelpText(isOn: Bool) -> String {
        if isOn {
            if let reason = controller.lastSmartAudioReason, !reason.isEmpty {
                return "Smart Sports Audio Auto-Focus Active (\(reason)) — Automatically shifts audio to crunch-time live games (45s dwell, 90s manual grace)"
            }
            return "Smart Sports Audio Auto-Focus On — Automatically shifts audio to crunch-time live games (45s dwell, 90s manual grace)"
        }
        return "Enable Smart Sports Audio Auto-Focus — Automatically shifts Multiview audio to crunch-time live games (45s dwell, 90s manual grace)"
    }

    @ViewBuilder
    private var addStreamMenu: some View {
        let canAdd = controller.canAddMultiviewTile
        let isDisabled = controller.hasLiveFullscreenTab
        Button {
            isAddScreenPopoverPresented.toggle()
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "plus")
                        .font(AppIconFont.sm(weight: .bold))
                    Text(canAdd ? "Add Screen" : "4 / 4")
                        .font(AppFont.caption(weight: .semibold, tabular: true))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.lg)

                Image(systemName: "plus")
                    .font(AppIconFont.sm(weight: .bold))
                    .fixedSize()
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(isDisabled ? AppleTheme.textMuted : (canAdd ? Color.primary : AppleTheme.textSecondary))
            .frame(height: 28)
            .appleGlass(in: Capsule(style: .continuous), interactive: !isDisabled)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .help(
            isDisabled
                ? "Exit Fullscreen to Edit Grid"
                : (canAdd
                    ? "Add a Streaming Service, Open Tab, or Custom URL (up to 4)"
                    : "Grid Full (4/4) — Open Services or New Tab")
        )
        .popover(isPresented: $isAddScreenPopoverPresented, arrowEdge: .bottom) {
            AddScreenServicePickerPopover(
                controller: controller,
                initialMode: .addToGrid,
                onDismiss: { isAddScreenPopoverPresented = false }
            )
            .environment(\.font, AppFont.body)
        }
    }

    @ViewBuilder
    private var audioDuckMixMenu: some View {
        let duckOn = controller.settings.multiviewAudioDuckingEnabled
        let duckPercent = controller.settings.multiviewDuckVolumePercent
        Menu {
            Button {
                controller.setMultiviewAudioDucking(enabled: false)
            } label: {
                if !duckOn {
                    Label("Off (Mute Background)", systemImage: "checkmark")
                } else {
                    Text("Off (Mute Background)")
                }
            }

            Divider()

            duckPresetButton(percent: 15, title: "15% · Subtle Background", duckOn: duckOn, currentPercent: duckPercent)
            duckPresetButton(percent: 25, title: "25% · Watch-Along", duckOn: duckOn, currentPercent: duckPercent)
            duckPresetButton(percent: 40, title: "40% · Dual Commentary", duckOn: duckOn, currentPercent: duckPercent)

            Divider()

            Button("Reset Custom Mix") {
                controller.resetMultiviewMixer(showFeedback: true)
            }
            .disabled(!controller.hasCustomMultiviewMix)
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: duckOn ? "slider.horizontal.3" : "speaker.wave.2")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text(duckOn ? "Duck \(duckPercent)%" : "Mix")
                        .font(AppFont.caption(weight: duckOn ? .semibold : .medium, tabular: true))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: duckOn ? "slider.horizontal.3" : "speaker.wave.2")
                        .font(AppIconFont.sm(weight: .semibold))
                    Text(duckOn ? "\(duckPercent)%" : "Mix")
                        .font(AppFont.caption(weight: duckOn ? .semibold : .medium, tabular: true))
                }
                .fixedSize()
                .padding(.horizontal, AppSpacing.md)

                Image(systemName: duckOn ? "slider.horizontal.3" : "speaker.wave.2")
                    .font(AppIconFont.sm(weight: .semibold))
                    .fixedSize()
                    .padding(.horizontal, AppSpacing.md)
            }
            .foregroundStyle(duckOn ? AppleTheme.accentText : Color.primary.opacity(0.86))
            .frame(height: 28)
            .appleGlass(
                in: Capsule(style: .continuous),
                tint: duckOn ? AppleTheme.accentText.opacity(0.16) : nil,
                interactive: true
            )
            .contentShape(Capsule(style: .continuous))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(
            duckOn
                ? "Watch-Along Audio Mix: Background streams ducked to \(duckPercent)%"
                : "Watch-Along Audio Mix: Background streams muted"
        )
    }

    @ViewBuilder
    private func duckPresetButton(percent: Int, title: String, duckOn: Bool, currentPercent: Int) -> some View {
        Button {
            controller.setMultiviewAudioDucking(enabled: true, volumePercent: percent)
        } label: {
            if duckOn && currentPercent == percent {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }
}

/// Non-blocking Liquid Glass tile border and top-36pt-only pill overlay aligned pixel-for-pixel
/// with `FlippedTabHostContainerView` via `MultiviewGridLayout`.
/// Zero hit-testable views are placed over video bodies or bottom player scrubbers.
struct MultiviewOverlayView: View {
    @Bindable var controller: AppController
    @State private var hoveredActionPillTileID: UUID?
    @State private var volumePopoverTileID: UUID?

    var body: some View {
        GeometryReader { proxy in
            let tiles = controller.multiviewTabs
            let frames = MultiviewGridLayout.frames(
                forCount: tiles.count,
                in: proxy.size,
                mode: controller.multiviewLayoutMode,
                ratios: controller.multiviewSplitRatios
            )
            let dividers = MultiviewGridLayout.dividers(
                forCount: tiles.count,
                in: proxy.size,
                mode: controller.multiviewLayoutMode,
                ratios: controller.multiviewSplitRatios
            )

            ZStack(alignment: .topLeading) {
                if let soloTab = controller.soloMultiviewTab,
                   let soloIdx = tiles.firstIndex(where: { $0.id == soloTab.id }) {
                    let isHovered = (controller.hoveredMultiviewTileID == soloTab.id)
                        || (hoveredActionPillTileID == soloTab.id)
                        || (volumePopoverTileID == soloTab.id)
                    tileTopCornerControls(
                        tab: soloTab,
                        index: soloIdx,
                        totalCount: tiles.count,
                        isAudio: true,
                        showActions: isHovered,
                        tileWidth: proxy.size.width
                    )
                    .frame(width: proxy.size.width, height: 36, alignment: .top)
                } else {
                    ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tab in
                        if index < frames.count {
                            let rect = frames[index]
                            let isAudio = (controller.multiviewAudioTab?.id == tab.id)
                            let isFocused = (controller.selectedTabID == tab.id)
                            let isHovered = (volumePopoverTileID == tab.id)
                                || (controller.activeMultiviewDividerDragID == nil
                                    && ((controller.hoveredMultiviewTileID == tab.id) || (hoveredActionPillTileID == tab.id)))

                            // 0. Per-tile load failure / WebContent crash recovery card (strictly scoped to this tile's rect)
                            if let tileError = tab.loadError {
                                TabErrorOverlayView(
                                    error: tileError,
                                    isCompactTile: true,
                                    onRetry: { tab.reloadOrStop() }
                                )
                                .frame(width: rect.width, height: rect.height)
                                .clipShape(RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous))
                                .position(x: rect.midX, y: rect.midY)
                            }

                            // 1. Non-interactive rounded border (100% pass-through to WKWebView)
                            RoundedRectangle(cornerRadius: AppRadius.xl, style: .continuous)
                                .strokeBorder(
                                    borderColor(isAudio: isAudio, isFocused: isFocused),
                                    lineWidth: isAudio ? 2.0 : 1.0
                                )
                                .frame(width: rect.width, height: rect.height)
                                .position(x: rect.midX, y: rect.midY)
                                .allowsHitTesting(false)

                            // 2. Compact top-36pt corner controls (only the two corner pills accept hits;
                            // empty space between them and everything below y+36 passes straight to WKWebView).
                            tileTopCornerControls(
                                tab: tab,
                                index: index,
                                totalCount: tiles.count,
                                isAudio: isAudio,
                                showActions: isHovered,
                                tileWidth: rect.width
                            )
                            .frame(width: rect.width, height: 36, alignment: .top)
                            .offset(x: rect.minX, y: rect.minY)
                        }
                    }

                    // 3. Purely visual Liquid Glass divider pills & live drag ratio capsules (100% non-hit-tested;
                    // AppKit MultiviewDividerNSView handles 120Hz cursor & drag hit-testing underneath).
                    ForEach(dividers) { divider in
                        let isDragging = controller.activeMultiviewDividerDragID == divider.id
                        let isHovering = controller.hoveredMultiviewDividerID == divider.id
                        if isDragging || isHovering {
                            dividerVisual(for: divider, isDragging: isDragging)
                        }
                    }
                }
            }
        }
        .onChange(of: controller.multiviewTabIDs) { _, newIDs in
            if let openID = volumePopoverTileID, !newIDs.contains(openID) {
                volumePopoverTileID = nil
            }
        }
    }

    @ViewBuilder
    private func dividerVisual(for divider: MultiviewDividerDescriptor, isDragging: Bool) -> some View {
        let isVertical = divider.axis == .vertical
        let pillWidth: CGFloat = isVertical ? 4 : 44
        let pillHeight: CGFloat = isVertical ? 44 : 4

        ZStack {
            Capsule(style: .continuous)
                .fill(isDragging ? AppleTheme.accentText : Color.primary.opacity(0.36))
                .frame(width: pillWidth, height: pillHeight)
                .shadow(color: Color.black.opacity(isDragging ? 0.38 : 0.18), radius: 3, y: 1)

            if isDragging {
                Text("\(divider.leadingPercent)% / \(divider.trailingPercent)%")
                    .font(AppFont.micro(weight: .semibold, tabular: true))
                    .foregroundStyle(.white)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xxs)
                    .appleGlass(
                        in: Capsule(style: .continuous),
                        tint: Color.black.opacity(0.68)
                    )
                    .environment(\.colorScheme, .dark)
                    .fixedSize()
                    .offset(x: isVertical ? 36 : 0, y: isVertical ? 0 : -22)
            }
        }
        .position(x: divider.frame.midX, y: divider.frame.midY)
        .allowsHitTesting(false)
        .transition(.opacity)
        .animation(.easeOut(duration: 0.12), value: isDragging)
    }

    private func borderColor(isAudio: Bool, isFocused: Bool) -> Color {
        if isAudio {
            return AppleTheme.accentText.opacity(0.92)
        }
        if isFocused {
            return Color.white.opacity(0.32)
        }
        return Color.primary.opacity(0.16)
    }

    @ViewBuilder
    private func tileTopCornerControls(
        tab: BrowserTab,
        index: Int,
        totalCount: Int,
        isAudio: Bool,
        showActions: Bool,
        tileWidth: CGFloat
    ) -> some View {
        // Only the two compact pills inside this top 36pt bar accept pointer hits;
        // the empty space between them passes clicks straight through to the WKWebView.
        LiquidGlassGroup(spacing: AppSpacing.sm) {
            HStack(alignment: .center, spacing: AppSpacing.sm) {
                tileAudioBadge(
                    tab: tab,
                    slotNumber: index + 1,
                    isAudio: isAudio,
                    maxWidth: max(90, tileWidth - 200)
                )

                if controller.stalledMultiviewTabIDs.contains(tab.id) {
                    Button {
                        controller.recoverStalledMultiviewTile(id: tab.id)
                    } label: {
                        HStack(spacing: AppSpacing.xs) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(AppIconFont.xs(weight: .semibold))
                            Text("Stream Stalled · Recover")
                                .font(AppFont.micro(weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, AppSpacing.md)
                        .frame(height: 24)
                        .background(AppleTheme.warning.opacity(0.92), in: Capsule(style: .continuous))
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Recover stalled stream")
                }

                Spacer(minLength: AppSpacing.sm)

                if showActions {
                    tileActionPill(tab: tab, index: index, totalCount: totalCount, isAudio: isAudio)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.top, AppSpacing.md)
        .animation(.easeOut(duration: 0.14), value: showActions)
    }

    @ViewBuilder
    private func tileAudioBadge(
        tab: BrowserTab,
        slotNumber: Int,
        isAudio: Bool,
        maxWidth: CGFloat
    ) -> some View {
        let isSilentCompanionWeb = tab.isCompanionTab && !tab.mediaStatus.hasVideo
        let effective = controller.effectiveMultiviewVolume(for: tab.id)
        let isMuted = effective.muted || effective.volumePercent == 0
        let hasCustomVolume = controller.multiviewCustomVolumes[tab.id] != nil
        let badgeIcon: String = {
            if isSilentCompanionWeb { return "globe" }
            if isMuted { return "speaker.slash.fill" }
            return isAudio ? "waveform" : "speaker.wave.1.fill"
        }()
        let badgeIconColor: Color = {
            if isSilentCompanionWeb { return Color.white.opacity(0.86) }
            if isMuted { return Color.white.opacity(0.82) }
            if isAudio || hasCustomVolume { return AppleTheme.accentText }
            return Color.white.opacity(0.86)
        }()
        let showVolumePercent = !isSilentCompanionWeb && !isMuted && (!isAudio || hasCustomVolume)

        Button {
            if isSilentCompanionWeb {
                controller.selectTab(id: tab.id)
            } else if isAudio {
                controller.toggleMute(tabID: tab.id)
            } else {
                controller.focusMultiviewAudio(tabID: tab.id, showFeedback: false)
            }
        } label: {
            HStack(spacing: AppSpacing.xs) {
                Text("\(slotNumber)")
                    .font(AppFont.micro(weight: .bold, tabular: true))
                    .foregroundStyle(.white)
                    .frame(width: 16, height: 16)
                    .background(
                        Circle()
                            .fill(isAudio ? AppleTheme.accentFill : Color.white.opacity(0.22))
                    )

                Image(systemName: badgeIcon)
                    .font(AppIconFont.xs(weight: .semibold))
                    .foregroundStyle(badgeIconColor)

                if showVolumePercent {
                    Text("\(effective.volumePercent)%")
                        .font(AppFont.micro(weight: .semibold, tabular: true))
                        .foregroundStyle(hasCustomVolume ? AppleTheme.accentText : Color.white.opacity(0.88))
                        .fixedSize()
                }

                if tileTitleVisible(maxWidth: maxWidth) {
                    Text(controller.effectiveTitle(for: tab))
                        .font(AppFont.caption(weight: .medium))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                if tab.mediaStatus.isHDR {
                    AppleHDRBadge(onDarkMedia: true)
                }
            }
            .padding(.leading, AppSpacing.xs)
            .padding(.trailing, AppSpacing.md)
            .frame(height: 26)
            .appleGlass(
                in: Capsule(style: .continuous),
                tint: isAudio ? Color.black.opacity(0.58) : Color.black.opacity(0.46),
                interactive: true
            )
            .environment(\.colorScheme, .dark)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: min(240, maxWidth), alignment: .leading)
        .help(isAudio ? "Active Audio Stream — Click to Mute/Unmute (⌘⌥\(slotNumber))" : "Switch Audio to Stream \(slotNumber) (⌘⌥\(slotNumber))")
    }

    private func tileTitleVisible(maxWidth: CGFloat) -> Bool {
        maxWidth >= 110
    }

    @ViewBuilder
    private func tileActionPill(tab: BrowserTab, index: Int, totalCount: Int, isAudio: Bool) -> some View {
        let isYTTV = YouTubeURLRouter.isYouTubeTVHost(tab.url.host)
        let isCompanion = tab.isCompanionTab
        let isSoloed = (controller.soloMultiviewTabID == tab.id)
        let companionServiceName = isCompanion ? StreamingServiceCatalog.service(matchingURL: tab.url)?.name : nil
        let effective = controller.effectiveMultiviewVolume(for: tab.id)
        let isPopoverOpen = (volumePopoverTileID == tab.id)
        let hasCustomVolume = controller.multiviewCustomVolumes[tab.id] != nil
        let volumeIcon: String = {
            if effective.muted || effective.volumePercent == 0 {
                return "speaker.slash.fill"
            }
            return effective.volumePercent < 50 ? "speaker.wave.1.fill" : "speaker.wave.2.fill"
        }()

        // Strictly <= 5 compact icons in top-36pt pill (never encroaches on bottom 64pt video scrubber).
        HStack(spacing: AppSpacing.xxs) {
            // 1. Per-Tile Volume Slider Popover
            Button {
                volumePopoverTileID = isPopoverOpen ? nil : tab.id
            } label: {
                Image(systemName: volumeIcon)
                    .font(AppIconFont.xs(weight: .semibold))
                    .foregroundStyle((isPopoverOpen || hasCustomVolume) ? AppleTheme.accentText : .white.opacity(0.92))
                    .minHitTarget(24, shape: Circle())
            }
            .buttonStyle(.plain)
            .help("Tile Volume (\(effective.volumePercent)%)")
            .popover(
                isPresented: Binding(
                    get: { volumePopoverTileID == tab.id },
                    set: { open in
                        if open {
                            volumePopoverTileID = tab.id
                        } else if volumePopoverTileID == tab.id {
                            volumePopoverTileID = nil
                        }
                    }
                ),
                arrowEdge: .bottom
            ) {
                tileVolumePopoverContent(tab: tab, slotNumber: index + 1, isAudio: isAudio)
            }

            // 2. Zero-Latency Solo / Back to Grid
            tileIconButton(
                systemImage: isSoloed ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                helpText: isSoloed ? "Back to Multiview Grid (Esc / ⌘⌥Z)" : "Solo / Expand Tile (⌘⌥Z)"
            ) {
                controller.toggleMultiviewSolo(tabID: tab.id)
            }

            // 3. Live Stream Sync Micro-Nudge (-5s, -1s, +1s, Jump to Live)
            if tab.mediaStatus.hasVideo {
                Menu {
                    Button("Nudge Back −5s") {
                        controller.nudgeMultiviewTile(id: tab.id, seconds: -5)
                    }
                    .font(AppFont.body(tabular: true))
                    Button("Nudge Back −1s") {
                        controller.nudgeMultiviewTile(id: tab.id, seconds: -1)
                    }
                    .font(AppFont.body(tabular: true))
                    Button("Nudge Forward +1s") {
                        controller.nudgeMultiviewTile(id: tab.id, seconds: 1)
                    }
                    .font(AppFont.body(tabular: true))
                    Divider()
                    Button("Jump to Live Edge") {
                        controller.jumpMultiviewTileToLive(id: tab.id)
                    }
                    .font(AppFont.body)
                } label: {
                    Image(systemName: "clock.arrow.2.circlepath")
                        .font(AppIconFont.xs(weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .minHitTarget(24, shape: Circle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Live Stream Sync Micro-Nudge")
            }

            // 4. Overflow Tile Actions (Reload/Browse, Reorder, Promote, Open in Safari, Exit to Single View)
            Menu {
                if isCompanion {
                    Button("Reload Stream") {
                        tab.reloadOrStop()
                    }
                    Button(companionServiceName.map { "Browse \($0)" } ?? "Browse Service Home") {
                        controller.navigateMultiviewTileToBrowse(id: tab.id)
                    }
                } else {
                    Button(isYTTV ? "Open YouTube TV Live Guide" : "Browse YouTube in This Tile") {
                        controller.navigateMultiviewTileToBrowse(id: tab.id)
                    }
                    Button("Reload Stream") {
                        tab.reloadOrStop()
                    }
                }
                Divider()

                if !isSoloed {
                    if index > 0 {
                        Button("Promote to Main Tile") {
                            controller.promoteMultiviewTileToPrimary(id: tab.id)
                        }
                        Button("Move Tile Left") {
                            controller.moveMultiviewTile(id: tab.id, by: -1)
                        }
                    }
                    if index < totalCount - 1 {
                        Button("Move Tile Right") {
                            controller.moveMultiviewTile(id: tab.id, by: 1)
                        }
                    }
                    Divider()
                }
                let showCleanBoxAction = controller.settings.cleanBoxStreamingPlayers
                    && (tab.mediaStatus.isCleanBoxActive || tab.isCleanBoxBypassed)
                if showCleanBoxAction {
                    Button(tab.isCleanBoxBypassed ? "Clean-Box Video" : "Show Full Page") {
                        controller.toggleCleanBox(forTabID: tab.id)
                    }
                    Divider()
                }
                Button("Expand to Single View") {
                    controller.exitMultiview(focusTabID: tab.id)
                }
                Button("Open in Safari") {
                    controller.openURLInSafari(tab.url)
                }
                Divider()
                Button("Remove from Multiview", role: .destructive) {
                    controller.removeTileFromMultiview(id: tab.id)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(AppIconFont.xs(weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .minHitTarget(24, shape: Circle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Tile Options")

            // 5. Remove Tile
            tileIconButton(
                systemImage: "xmark",
                helpText: "Remove from Multiview"
            ) {
                controller.removeTileFromMultiview(id: tab.id)
            }
        }
        .padding(.horizontal, AppSpacing.xs)
        .frame(height: 26)
        .appleGlass(
            in: Capsule(style: .continuous),
            tint: Color.black.opacity(0.54),
            interactive: true
        )
        .environment(\.colorScheme, .dark)
        .onHover { hovering in
            hoveredActionPillTileID = hovering ? tab.id : (hoveredActionPillTileID == tab.id ? nil : hoveredActionPillTileID)
        }
    }

    @ViewBuilder
    private func tileVolumePopoverContent(tab: BrowserTab, slotNumber: Int, isAudio: Bool) -> some View {
        let effective = controller.effectiveMultiviewVolume(for: tab.id)
        let hasCustomVolume = controller.multiviewCustomVolumes[tab.id] != nil
        let statusLabel: String = {
            if effective.muted || effective.volumePercent == 0 {
                return hasCustomVolume ? "Custom Mix · Muted" : "Muted"
            }
            if hasCustomVolume {
                return "Custom Mix"
            }
            if isAudio {
                return "Focused Audio"
            }
            return controller.settings.multiviewAudioDuckingEnabled
                ? "Ducked Background (\(controller.settings.multiviewDuckVolumePercent)%)"
                : "Background"
        }()

        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                Text("\(slotNumber)")
                    .font(AppFont.micro(weight: .bold, tabular: true))
                    .foregroundStyle(.white)
                    .frame(width: 18, height: 18)
                    .background(
                        Circle()
                            .fill(isAudio ? AppleTheme.accentFill : Color.white.opacity(0.20))
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(controller.effectiveTitle(for: tab))
                        .font(AppFont.callout(weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Text(statusLabel)
                        .font(AppFont.micro(weight: .medium))
                        .foregroundStyle(hasCustomVolume ? AppleTheme.accentText : AppleTheme.textSecondary)
                }

                Spacer(minLength: AppSpacing.sm)

                Text("\(effective.volumePercent)%")
                    .font(AppFont.callout(weight: .bold, tabular: true))
                    .foregroundStyle(effective.muted || effective.volumePercent == 0 ? AppleTheme.textSecondary : .primary)
            }

            Slider(
                value: Binding(
                    get: { Double(controller.effectiveMultiviewVolume(for: tab.id).volumePercent) },
                    set: { newVal in
                        controller.setMultiviewTileVolume(tabID: tab.id, volumePercent: Int(newVal.rounded()))
                    }
                ),
                in: 0...100,
                step: 5
            )
            .controlSize(.small)
            .tint(AppleTheme.accentFill)

            HStack(spacing: AppSpacing.xs) {
                ForEach([0, 15, 50, 100], id: \.self) { preset in
                    let isSelected = effective.volumePercent == preset
                    Button {
                        controller.setMultiviewTileVolume(tabID: tab.id, volumePercent: preset)
                    } label: {
                        Text(preset == 0 ? "Mute" : "\(preset)%")
                            .font(AppFont.caption(weight: isSelected ? .semibold : .medium, tabular: true))
                            .frame(maxWidth: .infinity)
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? AppleTheme.accentFill : Color.primary.opacity(0.10))
                            )
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !isAudio || controller.hasCustomMultiviewMix {
                Divider()

                HStack(spacing: AppSpacing.sm) {
                    if !isAudio {
                        Button {
                            controller.focusMultiviewAudio(tabID: tab.id, showFeedback: false)
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "waveform")
                                    .font(AppIconFont.xs(weight: .semibold))
                                Text("Focus")
                                    .font(AppFont.caption(weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.primary.opacity(0.10))
                            )
                            .foregroundStyle(Color.primary)
                        }
                        .buttonStyle(.plain)
                    }

                    if controller.hasCustomMultiviewMix {
                        Button {
                            controller.resetMultiviewMixer()
                        } label: {
                            HStack(spacing: AppSpacing.xs) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(AppIconFont.xs(weight: .semibold))
                                Text("Reset Mix")
                                    .font(AppFont.caption(weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .minHitTarget(24, shape: Capsule(style: .continuous))
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AppleTheme.accentText.opacity(0.18))
                            )
                            .foregroundStyle(AppleTheme.accentText)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(AppSpacing.lg)
        .frame(width: 248)
        .background(DarkPopoverAppearanceSyncView())
        .foregroundStyle(Color.primary)
        .preferredColorScheme(.dark)
        .environment(\.font, AppFont.body)
    }

    @ViewBuilder
    private func tileIconButton(
        systemImage: String,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(AppIconFont.xs(weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .minHitTarget(24, shape: Circle())
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

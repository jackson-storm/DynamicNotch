//
//  NotchSettingsObserver.swift
//  DynamicNotch
//

import SwiftUI
import Combine

@MainActor
final class NotchSettingsObserver {
    private let settingsViewModel: SettingsViewModel
    private let notchViewModel: NotchViewModel
    private let wifiViewModel: WifiViewModel
    private let vpnViewModel: VpnViewModel
    private let nowPlayingViewModel: NowPlayingViewModel
    private let downloadViewModel: DownloadViewModel
    private let timerViewModel: TimerViewModel
    private let localTimerViewModel: LocalTimerViewModel
    private let screenRecordingViewModel: ScreenRecordingViewModel
    private let lockScreenManager: LockScreenManager
    private let connectivityHandler: NotchConnectivityEventsHandler
    private let mediaHandler: NotchMediaEventsHandler
    private let downloadHandler: NotchDownloadEventsHandler
    private let dragAndDropHandler: NotchDragAndDropEventsHandler
    private let timerHandler: NotchTimerEventsHandler
    private let localTimerHandler: NotchLocalTimerEventsHandler
    private let lockScreenHandler: NotchLockScreenEventsHandler
    private let focusHandler: NotchFocusEventsHandler
    private let onLanguageChanged: (DynamicNotchLanguage) -> Void
    private var cancellables = Set<AnyCancellable>()

    init(
        settingsViewModel: SettingsViewModel,
        notchViewModel: NotchViewModel,
        wifiViewModel: WifiViewModel,
        vpnViewModel: VpnViewModel,
        nowPlayingViewModel: NowPlayingViewModel,
        downloadViewModel: DownloadViewModel,
        timerViewModel: TimerViewModel,
        localTimerViewModel: LocalTimerViewModel,
        screenRecordingViewModel: ScreenRecordingViewModel,
        lockScreenManager: LockScreenManager,
        connectivityHandler: NotchConnectivityEventsHandler,
        mediaHandler: NotchMediaEventsHandler,
        downloadHandler: NotchDownloadEventsHandler,
        dragAndDropHandler: NotchDragAndDropEventsHandler,
        timerHandler: NotchTimerEventsHandler,
        localTimerHandler: NotchLocalTimerEventsHandler,
        lockScreenHandler: NotchLockScreenEventsHandler,
        focusHandler: NotchFocusEventsHandler,
        onLanguageChanged: @escaping (DynamicNotchLanguage) -> Void
    ) {
        self.settingsViewModel = settingsViewModel
        self.notchViewModel = notchViewModel
        self.wifiViewModel = wifiViewModel
        self.vpnViewModel = vpnViewModel
        self.nowPlayingViewModel = nowPlayingViewModel
        self.downloadViewModel = downloadViewModel
        self.timerViewModel = timerViewModel
        self.localTimerViewModel = localTimerViewModel
        self.screenRecordingViewModel = screenRecordingViewModel
        self.lockScreenManager = lockScreenManager
        self.connectivityHandler = connectivityHandler
        self.mediaHandler = mediaHandler
        self.downloadHandler = downloadHandler
        self.dragAndDropHandler = dragAndDropHandler
        self.timerHandler = timerHandler
        self.localTimerHandler = localTimerHandler
        self.lockScreenHandler = lockScreenHandler
        self.focusHandler = focusHandler
        self.onLanguageChanged = onLanguageChanged

        startObserving()
    }

    private func startObserving() {
        observeConnectivitySettings()
        observeMediaAndFilesSettings()
        observeScreenRecordingSettings()
        observeLockScreenSettings()
        observeGeneralSettings()
    }

    private func observeConnectivitySettings() {
        settingsViewModel.connectivity.$isFocusOnTemporaryActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Focus.active.id))

                if isEnabled {
                    guard DoNotDisturbManager.shared.isDoNotDisturbActive else { return }
                    let modeType = FocusModeType.resolve(
                        identifier: DoNotDisturbManager.shared.currentFocusModeIdentifier,
                        name: DoNotDisturbManager.shared.currentFocusModeName
                    )
                    self.focusHandler.refreshActiveFocusPresentation(modeType: modeType)
                } else if self.notchViewModel.notchModel.temporaryNotificationContent?.id == NotchContentRegistry.Focus.active.id {
                    self.notchViewModel.hideTemporaryNotification()
                }
            }
            .store(in: &cancellables)

        settingsViewModel.connectivity.$focusAppearanceStyle
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                guard self.settingsViewModel.isTemporaryActivityEnabled(.focusOn) else { return }
                guard DoNotDisturbManager.shared.isDoNotDisturbActive else { return }

                let modeType = FocusModeType.resolve(
                    identifier: DoNotDisturbManager.shared.currentFocusModeIdentifier,
                    name: DoNotDisturbManager.shared.currentFocusModeName
                )
                self.focusHandler.refreshActiveFocusPresentation(modeType: modeType)
            }
            .store(in: &cancellables)

        settingsViewModel.connectivity.$isHotspotLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.wifiViewModel.hotspotActive {
                        self.connectivityHandler.handleWifi(.hotspotActive)
                    }
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Wifi.hotspot.id))
                }
            }
            .store(in: &cancellables)

        settingsViewModel.connectivity.$hotspotAppearanceStyle
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                guard self.settingsViewModel.connectivity.isHotspotLiveActivityEnabled else { return }
                guard self.wifiViewModel.hotspotActive else { return }

                self.connectivityHandler.handleWifi(.hotspotActive)
            }
            .store(in: &cancellables)

        settingsViewModel.connectivity.$isVpnLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.vpnViewModel.vpnConnected {
                        self.connectivityHandler.handleVpn(.vpnConnected)
                    }
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Vpn.vpn.id))
                }
            }
            .store(in: &cancellables)

        settingsViewModel.$isVpnSettingsTabActive
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] isActive in
                guard let self else { return }
                if isActive {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Vpn.vpn.id))
                } else {
                    if self.settingsViewModel.isLiveActivityEnabled(.vpn) && self.vpnViewModel.vpnConnected {
                        self.connectivityHandler.handleVpn(.vpnConnected)
                    }
                }
            }
            .store(in: &cancellables)
    }

    private func observeMediaAndFilesSettings() {
        settingsViewModel.mediaAndFiles.$isNowPlayingLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.nowPlayingViewModel.hasActiveSession {
                        self.mediaHandler.handleNowPlaying(.started)
                    }
                } else {
                    self.mediaHandler.cancelDeferredNowPlayingHide()
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Media.nowPlaying.id))
                }
            }
            .store(in: &cancellables)

        Publishers.CombineLatest(
            settingsViewModel.mediaAndFiles.$isNowPlayingPauseHideTimerEnabled.removeDuplicates(),
            settingsViewModel.mediaAndFiles.$nowPlayingPauseHideDelay.removeDuplicates()
        )
        .sink { [weak self] _, _ in
            guard let self else { return }
            guard self.settingsViewModel.isLiveActivityEnabled(.nowPlaying) else { return }
            guard self.nowPlayingViewModel.hasActiveSession else { return }

            self.mediaHandler.syncNowPlayingPlaybackState()
        }
        .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$isDownloadsLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.downloadViewModel.hasActiveDownloads {
                        self.downloadHandler.handleDownload(.started)
                    }
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Media.download.id))
                }
            }
            .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$isDragAndDropLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    self.dragAndDropHandler.refreshDragAndDropPresentation()
                    self.dragAndDropHandler.syncFileTrayLiveActivity()
                } else {
                    self.dragAndDropHandler.hideAllDragAndDropActivities()
                }
            }
            .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$dragAndDropActivityMode
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.dragAndDropHandler.refreshDragAndDropPresentation()
                self?.dragAndDropHandler.syncFileTrayLiveActivity()
            }
            .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$isAirDropLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] _ in
                self?.dragAndDropHandler.refreshDragAndDropPresentation()
                self?.dragAndDropHandler.syncAirDropTransferLiveActivity()
            }
            .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$isTrayLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    self.dragAndDropHandler.syncFileTrayLiveActivity()
                } else {
                    self.notchViewModel.send(
                        .hideLiveActivity(id: NotchContentRegistry.DragAndDrop.trayActive.id)
                    )
                }
            }
            .store(in: &cancellables)

        settingsViewModel.mediaAndFiles.$isTimerLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.timerViewModel.snapshot != nil {
                        self.timerHandler.handleTimer(.started)
                    }
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.Media.timer.id))
                }
            }
            .store(in: &cancellables)
    }

    private func observeScreenRecordingSettings() {
        settingsViewModel.screenRecording.$isScreenRecordingLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                if isEnabled == false {
                    self?.notchViewModel.send(
                        .hideLiveActivity(id: NotchContentRegistry.ScreenRecording.active.id)
                    )
                }
            }
            .store(in: &cancellables)

        settingsViewModel.screenRecording.$screenRecordingStyle
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                guard let self else { return }
                if self.screenRecordingViewModel.isRecording,
                   self.settingsViewModel.isLiveActivityEnabled(.screenRecording) {
                    self.notchViewModel.send(
                        .showLiveActivity(
                            ScreenRecordingContent(
                                screenRecordingViewModel: self.screenRecordingViewModel,
                                settingsViewModel: self.settingsViewModel
                            )
                        )
                    )
                }
            }
            .store(in: &cancellables)
    }

    private func observeLockScreenSettings() {
        settingsViewModel.lockScreen.$isLockScreenLiveActivityEnabled
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                guard let self else { return }

                if isEnabled {
                    if self.lockScreenManager.isLocked {
                        self.lockScreenHandler.handleLockScreenEvent(.started)
                    }
                } else {
                    self.notchViewModel.send(.hideLiveActivity(id: NotchContentRegistry.LockScreen.activity.id))
                }
            }
            .store(in: &cancellables)
    }

    private func observeGeneralSettings() {
        notchViewModel.$notchModel
            .map(\.isLiveActivityExpanded)
            .removeDuplicates()
            .sink { [weak self] isExpanded in
                self?.mediaHandler.handleExpansionChange(isExpanded: isExpanded)
            }
            .store(in: &cancellables)

        localTimerViewModel.$state
            .dropFirst()
            .sink { [weak self] state in
                self?.localTimerHandler.handleLocalTimerStateChanged(state)
            }
            .store(in: &cancellables)

        settingsViewModel.application.$appLanguage
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] language in
                self?.onLanguageChanged(language)
            }
            .store(in: &cancellables)

        settingsViewModel.application.$notchLanguage
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] language in
                self?.onLanguageChanged(language.effectiveNotchLanguage)
            }
            .store(in: &cancellables)

        settingsViewModel.application.$notchWidth
            .dropFirst()
            .sink { [weak self] _ in
                self?.notchViewModel.updateDimensions()
            }
            .store(in: &cancellables)

        settingsViewModel.application.$notchHeight
            .dropFirst()
            .sink { [weak self] _ in
                self?.notchViewModel.updateDimensions()
            }
            .store(in: &cancellables)
    }
}

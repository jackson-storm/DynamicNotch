import SwiftUI
import Combine

private enum RestorableDismissedContent {
    case live(NotchContentProtocol)
    case temporary(NotchContentProtocol, duration: TimeInterval)
}

private struct MinimalBubbleExpansionSnapshot {
    let previousLiveActivityID: String?
    let previousPreferredLiveActivityID: String?
    let previousTemporaryNotification: NotchContentProtocol?
    let previousTemporaryDuration: TimeInterval?
}

@MainActor
final class NotchEngine: ObservableObject {
    @Published private(set) var notchModel = NotchModel()
    @Published private(set) var showNotch = false
    @Published private(set) var cachedStrokeColor: Color = .clear

    private let animationsProvider: () -> NotchAnimations
    private let configuredHideDelay: TimeInterval?
    private let configuredQueueDelay: TimeInterval?

    private var activeLiveActivities: [NotchContentProtocol] = []
    private var dismissedLiveActivityIDs: [String] = []

    private var temporaryTask: Task<Void, Never>?
    private var temporaryTimerID = UUID()

    private var queueTask: Task<Void, Never>?
    private var transitionTask: Task<Void, Never>?
    private(set) var isTransitioning = false
    private(set) var isRestoringLiveActivity = false
    private(set) var isExpandingFromMinimalBubble = false
    private(set) var activeShowAnimation: Animation?
    private(set) var activeHideAnimation: Animation?

    private var suspendedActivity: NotchContentProtocol?
    private var lastDismissedContent: RestorableDismissedContent?
    private var minimalBubbleExpansionSnapshot: MinimalBubbleExpansionSnapshot?
    private(set) var preferredLiveActivityID: String?
    private var currentTemporaryNotificationDuration: TimeInterval?
    private var eventQueue: [NotchState] = []

    func setPreferredLiveActivity(id: String?) {
        preferredLiveActivityID = id
    }

    func activateLiveActivity(id: String, expand: Bool = false) {
        dismissedLiveActivityIDs.removeAll(where: { $0 == id })

        guard let target = activeLiveActivities.first(where: { $0.id == id }) else {
            return
        }

        if expand, target.isExpandable {
            let isExpandingFromSecondaryOrHidden =
                notchModel.liveActivityContent?.id != target.id ||
                notchModel.temporaryNotificationContent != nil

            if isExpandingFromSecondaryOrHidden, minimalBubbleExpansionSnapshot == nil {
                minimalBubbleExpansionSnapshot = MinimalBubbleExpansionSnapshot(
                    previousLiveActivityID: notchModel.liveActivityContent?.id,
                    previousPreferredLiveActivityID: preferredLiveActivityID,
                    previousTemporaryNotification: notchModel.temporaryNotificationContent,
                    previousTemporaryDuration: currentTemporaryNotificationDuration
                )
            }

            preferredLiveActivityID = id

            if isExpandingFromSecondaryOrHidden {
                let hasVisibleContent = notchModel.content != nil || notchModel.secondaryLiveActivityContent != nil
                isExpandingFromMinimalBubble = true
                performTransition(
                    customDelay: hasVisibleContent ? nil : 0.0,
                    hide: { [weak self] in
                        guard let self else { return }
                        self.cancelTemporary()
                        let anim = self.notchModel.isLiveActivityExpanded
                            ? self.animations.collapseLiveActivity
                            : (self.notchModel.temporaryNotificationContent != nil ? self.animations.hideTemporary : self.animations.hideLiveActivity)
                        self.activeHideAnimation = anim
                    withAnimation(anim) {
                            self.notchModel.isExpanded = false
                            self.notchModel.isLiveActivityExpanded = false
                            self.notchModel.temporaryNotificationContent = nil
                            self.currentTemporaryNotificationDuration = nil
                            self.notchModel.liveActivityContent = nil
                            self.notchModel.secondaryLiveActivityContent = nil
                        }
                        self.isExpandingFromMinimalBubble = false
                    },
                    show: { [weak self] in
                        guard let self else { return }
                        guard let resolvedTarget = self.visibleActivity(id: id) else { return }
                        self.activeShowAnimation = self.animations.expandFromMinimalBubble
                        withAnimation(self.animations.expandFromMinimalBubble) {
                            self.notchModel.liveActivityContent = resolvedTarget
                            self.notchModel.isExpanded = true
                            self.syncSecondaryLiveActivity()
                        }
                    }
                )
                return
            }

            activeShowAnimation = animations.expandLiveActivity
        withAnimation(animations.expandLiveActivity) {
                notchModel.isExpanded = true
            }
        } else {
            preferredLiveActivityID = id
            refreshLiveActivityPriorities()
        }
    }

    func collapseExpandedContent() {
        guard notchModel.isExpanded || notchModel.isLiveActivityExpanded else { return }

        if let snapshot = minimalBubbleExpansionSnapshot {
            minimalBubbleExpansionSnapshot = nil
            preferredLiveActivityID = snapshot.previousPreferredLiveActivityID

            performTransition(
                hide: { [weak self] in
                    guard let self else { return }
                    self.activeHideAnimation = self.animations.collapseToMinimalBubble
                    withAnimation(self.animations.collapseToMinimalBubble) {
                        self.notchModel.isExpanded = false
                        self.notchModel.isLiveActivityExpanded = false
                        self.notchModel.liveActivityContent = nil
                        self.notchModel.temporaryNotificationContent = nil
                        self.syncSecondaryLiveActivity()
                    }
                },
                show: { [weak self] in
                    guard let self else { return }
                    self.activeShowAnimation = self.animations.showLiveActivity
                    withAnimation(self.animations.showLiveActivity) {
                        if let previousTemp = snapshot.previousTemporaryNotification {
                            self.notchModel.temporaryNotificationContent = previousTemp
                            self.currentTemporaryNotificationDuration = snapshot.previousTemporaryDuration
                        } else {
                            self.notchModel.liveActivityContent = self.visibleActivity(id: snapshot.previousLiveActivityID)
                                ?? self.highestPriorityVisibleActivity
                        }
                        self.syncSecondaryLiveActivity()
                    }
                    if let duration = snapshot.previousTemporaryDuration, !duration.isInfinite {
                        self.restartTemporaryTimer(duration: duration)
                    }
                }
            )
            return
        }

        if let temporaryContent = notchModel.temporaryNotificationContent {
            let duration = currentTemporaryNotificationDuration
            performTransition(
                hide: { [weak self] in
                    guard let self else { return }
                    self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                        self.notchModel.isExpanded = false
                        self.notchModel.isLiveActivityExpanded = false
                        self.notchModel.temporaryNotificationContent = nil
                    }
                },
                show: { [weak self] in
                    guard let self else { return }
                    self.activeShowAnimation = self.animations.showLiveActivity
                    withAnimation(self.animations.showLiveActivity) {
                        self.notchModel.temporaryNotificationContent = temporaryContent
                    }
                    if let duration, !duration.isInfinite {
                        self.restartTemporaryTimer(duration: duration)
                    }
                }
            )
            return
        }

        guard let liveID = notchModel.liveActivityContent?.id else {
            withAnimation(animations.collapseLiveActivity) {
                notchModel.isExpanded = false
                notchModel.isLiveActivityExpanded = false
                syncSecondaryLiveActivity()
            }
            return
        }

        performTransition(
            hide: { [weak self] in
                guard let self else { return }
                self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                    self.notchModel.isExpanded = false
                    self.notchModel.isLiveActivityExpanded = false
                    self.notchModel.liveActivityContent = nil
                    self.notchModel.secondaryLiveActivityContent = nil
                }
            },
            show: { [weak self] in
                guard let self else { return }
                self.activeShowAnimation = self.animations.showLiveActivity
                    withAnimation(self.animations.showLiveActivity) {
                    self.notchModel.liveActivityContent = self.visibleActivity(id: liveID)
                        ?? self.highestPriorityVisibleActivity
                    self.syncSecondaryLiveActivity()
                }
            }
        )
    }

    init(
        animations: @escaping () -> NotchAnimations,
        hideDelay: TimeInterval? = nil,
        queueDelay: TimeInterval? = nil
    ) {
        self.animationsProvider = animations
        self.configuredHideDelay = hideDelay
        self.configuredQueueDelay = queueDelay
    }

    var animations: NotchAnimations {
        animationsProvider()
    }

    private var hideDelay: TimeInterval {
        max(0, configuredHideDelay ?? animations.transitionDelay)
    }

    private var queueDelay: TimeInterval {
        max(0, configuredQueueDelay ?? 0.5)
    }

    private var strokeHideDelay: TimeInterval {
        max(0, hideDelay + 0.01)
    }

    var canExpandActiveLiveActivity: Bool {
        guard let content = notchModel.content else { return false }
        return !notchModel.isExpanded && content.isExpandable && content.expandsOnTap
    }

    var canExpand: Bool {
        canExpandActiveLiveActivity
    }

    var canRestoreDismissedContent: Bool {
        lastDismissedContent != nil || !dismissedLiveActivityIDs.isEmpty
    }

    var canRestore: Bool {
        canRestoreDismissedContent
    }

    var canOpenActiveWindowLink: Bool {
        notchModel.content?.windowLink != nil || notchModel.content?.widgetURL != nil
    }

    var canOpenWidgetURL: Bool {
        canOpenActiveWindowLink
    }

    func updateBaseGeometry(width: CGFloat, height: CGFloat, scale: CGFloat, isDynamicIsland: Bool) {
        guard notchModel.baseWidth != width ||
              notchModel.baseHeight != height ||
              notchModel.scale != scale ||
              notchModel.isDynamicIsland != isDynamicIsland else {
            return
        }
        notchModel.baseWidth = width
        notchModel.baseHeight = height
        notchModel.scale = scale
        notchModel.isDynamicIsland = isDynamicIsland
        notchModel.updateToken = UUID()
    }

    func send(_ notchState: NotchState) {
        switch notchState {
        case .showTemporaryNotification(let content, let duration):
            if notchModel.temporaryNotificationContent?.id == content.id {
                currentTemporaryNotificationDuration = duration

                withAnimation(animations.updateContent) {
                    notchModel.temporaryNotificationContent = content
                    notchModel.updateToken = UUID()
                }

                restartTemporaryTimer(duration: duration)
                eventQueue.removeAll {
                    if case .showTemporaryNotification(let queuedContent, _) = $0 {
                        return queuedContent.id == content.id
                    }
                    return false
                }
                return
            }

            if let index = eventQueue.firstIndex(where: {
                if case .showTemporaryNotification(let queuedContent, _) = $0 {
                    return queuedContent.id == content.id
                }
                return false
            }) {
                eventQueue[index] = notchState
                return
            }

        case .showLiveActivity(let content):
            dismissedLiveActivityIDs.removeAll(where: { $0 == content.id })
            updateLiveActivityStack(with: content)

            if notchModel.liveActivityContent?.id == content.id {
                withAnimation(animations.updateContent) {
                    notchModel.liveActivityContent = content
                    notchModel.updateToken = UUID()
                    syncSecondaryLiveActivity()
                }
                return
            }

        case .hideLiveActivity(let id):
            if minimalBubbleExpansionSnapshot?.previousLiveActivityID == id {
                minimalBubbleExpansionSnapshot = nil
            }
            if preferredLiveActivityID == id {
                preferredLiveActivityID = nil
            }
            let wasVisible = notchModel.liveActivityContent?.id == id
            activeLiveActivities.removeAll(where: { $0.id == id })
            dismissedLiveActivityIDs.removeAll(where: { $0 == id })
            if suspendedActivity?.id == id {
                suspendedActivity = nil
            }
            if case .live(let dismissedContent) = lastDismissedContent,
               dismissedContent.id == id {
                lastDismissedContent = nil
            }

            eventQueue.removeAll {
                if case .showLiveActivity(let content) = $0 {
                    return content.id == id
                }
                return false
            }

            if !wasVisible {
                syncSecondaryLiveActivity()
                return
            }

        case .hide:
            minimalBubbleExpansionSnapshot = nil
            preferredLiveActivityID = nil
            eventQueue.removeAll()

        case .dismissLiveActivity:
            break
        }

        eventQueue.append(notchState)
        processQueue()
    }

    func hideTemporaryNotification() {
        guard notchModel.temporaryNotificationContent != nil,
              !notchModel.isLiveActivityExpanded else { return }

        cancelTemporary()

        performTransition(
            hide: { [weak self] in
                guard let self else { return }
                self.activeHideAnimation = self.animations.hideTemporary
                withAnimation(self.animations.hideTemporary) {
                    self.notchModel.temporaryNotificationContent = nil
                    self.currentTemporaryNotificationDuration = nil
                }
            },
            show: { [weak self] in
                guard let self else { return }
                self.activeShowAnimation = self.animations.showLiveActivity
                withAnimation(self.animations.showLiveActivity) {
                    self.notchModel.liveActivityContent = self.highestPriorityVisibleActivity
                    self.suspendedActivity = nil
                    self.syncSecondaryLiveActivity()
                }
            }
        )
    }

    func dismissActiveContent() {
        if let temporaryContent = notchModel.temporaryNotificationContent {
            guard temporaryContent.isDismissible else { return }
            if temporaryContent.isRestorable {
                lastDismissedContent = .temporary(
                    temporaryContent,
                    duration: currentTemporaryNotificationDuration ?? .infinity
                )
            }
            hideTemporaryNotification()
            return
        }

        guard let liveActivityContent = notchModel.liveActivityContent else { return }
        guard liveActivityContent.isDismissible else { return }
        if liveActivityContent.isRestorable {
            lastDismissedContent = .live(liveActivityContent)
            recordDismissedLiveActivity(id: liveActivityContent.id)
            send(.dismissLiveActivity(id: liveActivityContent.id))
        } else {
            send(.hideLiveActivity(id: liveActivityContent.id))
        }
    }

    func restoreDismissedContent() {
        notchModel.isLiveActivityExpanded = false
        if let lastDismissedContent {
            self.lastDismissedContent = nil

            switch lastDismissedContent {
            case .live(let content):
                restoreDismissedLiveActivity(preferredID: content.id)

            case .temporary(let content, let duration):
                send(.showTemporaryNotification(content, duration: duration))
            }
            return
        }

        restoreDismissedLiveActivity()
    }

    func refreshLiveActivityPriorities() {
        sortActiveLiveActivitiesByPriority()

        guard let bestVisible = highestPriorityVisibleActivity else {
            return
        }

        if notchModel.temporaryNotificationContent != nil {
            suspendedActivity = bestVisible
            return
        }

        guard bestVisible.id != notchModel.liveActivityContent?.id else {
            return
        }

        eventQueue.append(.showLiveActivity(bestVisible))
        processQueue()
    }

    func openActiveWindowLink() {
        if let widgetURL = notchModel.content?.widgetURL {
            widgetURL()
        } else {
            notchModel.content?.windowLink?()
        }
    }

    func handleActiveContentTap() {
        guard canExpandActiveLiveActivity else { return }

        if notchModel.temporaryNotificationContent != nil {
            cancelTemporary()
        }

        if notchModel.isDynamicIsland,
           notchModel.temporaryNotificationContent == nil,
           notchModel.secondaryLiveActivityContent != nil,
           let primary = notchModel.liveActivityContent {
            let primaryID = primary.id

            if minimalBubbleExpansionSnapshot == nil {
                minimalBubbleExpansionSnapshot = MinimalBubbleExpansionSnapshot(
                    previousLiveActivityID: primaryID,
                    previousPreferredLiveActivityID: preferredLiveActivityID,
                    previousTemporaryNotification: nil,
                    previousTemporaryDuration: nil
                )
            }

            isExpandingFromMinimalBubble = true
            performTransition(
                hide: { [weak self] in
                    guard let self else { return }
                    self.activeHideAnimation = self.animations.hideLiveActivity
                    withAnimation(self.animations.hideLiveActivity) {
                        self.notchModel.isExpanded = false
                        self.notchModel.isLiveActivityExpanded = false
                        self.notchModel.liveActivityContent = nil
                        self.notchModel.secondaryLiveActivityContent = nil
                    }
                    self.isExpandingFromMinimalBubble = false
                },
                show: { [weak self] in
                    guard let self else { return }
                    guard let resolvedTarget = self.visibleActivity(id: primaryID) else { return }
                    self.activeShowAnimation = self.animations.expandFromMinimalBubble
                    withAnimation(self.animations.expandFromMinimalBubble) {
                        self.notchModel.liveActivityContent = resolvedTarget
                        self.notchModel.isExpanded = true
                        self.syncSecondaryLiveActivity()
                    }
                }
            )
            return
        }

        activeShowAnimation = animations.expandLiveActivity
        withAnimation(animations.expandLiveActivity) {
            notchModel.isExpanded = true
        }
    }

    func handleOutsideClick() {
        if UserDefaults.standard.bool(forKey: "isNotchLocked") {
            return
        }

        if notchModel.isExpanded && !notchModel.isLiveActivityExpanded {
            collapseExpandedContent()
            return
        }

        if let tempID = notchModel.temporaryNotificationContent?.id,
           tempID == NotchContentRegistry.Media.localTimerSetup.id || tempID == VpnShortcutNotchContent.contentID {
            hideTemporaryNotification()
            return
        }

        guard notchModel.isLiveActivityExpanded else { return }

        if minimalBubbleExpansionSnapshot != nil {
            collapseExpandedContent()
            return
        }

        if let temporaryContent = notchModel.temporaryNotificationContent {
            let duration = currentTemporaryNotificationDuration
            performTransition(
                hide: { [weak self] in
                    guard let self else { return }
                    self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                        self.notchModel.isLiveActivityExpanded = false
                        self.notchModel.temporaryNotificationContent = nil
                    }
                },
                show: { [weak self] in
                    guard let self else { return }
                    self.activeShowAnimation = self.animations.showLiveActivity
                withAnimation(self.animations.showLiveActivity) {
                        self.notchModel.temporaryNotificationContent = temporaryContent
                    }
                    if let duration, !duration.isInfinite {
                        self.restartTemporaryTimer(duration: duration)
                    }
                }
            )
            return
        }

        collapseExpandedContent()
    }

    func handleStrokeVisibility() {
        if let content = notchModel.content {
            cachedStrokeColor = content.strokeColor
            showNotch = true
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + strokeHideDelay) { [weak self] in
                guard let self, self.notchModel.content == nil else { return }
                self.cachedStrokeColor = .clear
                self.showNotch = false
            }
        }
    }

    // An activity can finish while the old view is hidden. Resolve IDs against
    // the live stack at presentation time, never restore a captured content value.
    private func visibleActivity(id: String?) -> NotchContentProtocol? {
        guard let id, !dismissedLiveActivityIDs.contains(id) else { return nil }
        return activeLiveActivities.first { $0.id == id }
    }

    private var highestPriorityVisibleActivity: NotchContentProtocol? {
        visibleActivity(id: preferredLiveActivityID)
            ?? activeLiveActivities.first { !dismissedLiveActivityIDs.contains($0.id) }
    }

    private func recordDismissedLiveActivity(id: String) {
        if preferredLiveActivityID == id {
            preferredLiveActivityID = nil
        }
        dismissedLiveActivityIDs.removeAll(where: { $0 == id })
        dismissedLiveActivityIDs.append(id)
    }

    private func restoreDismissedLiveActivity(preferredID: String? = nil) {
        if let preferredID {
            dismissedLiveActivityIDs.removeAll(where: { $0 == preferredID })

            if let content = activeLiveActivities.first(where: { $0.id == preferredID }) {
                presentRestoredLiveActivity(content)
                return
            }
        }

        while let nextID = dismissedLiveActivityIDs.popLast() {
            if let content = activeLiveActivities.first(where: { $0.id == nextID }) {
                presentRestoredLiveActivity(content)
                return
            }
        }
    }

    private func presentRestoredLiveActivity(_ content: NotchContentProtocol) {
        guard notchModel.isDynamicIsland,
              notchModel.temporaryNotificationContent == nil,
              notchModel.liveActivityContent != nil else {
            send(.showLiveActivity(content))
            return
        }

        if let index = activeLiveActivities.firstIndex(where: { $0.stackID == content.stackID }) {
            activeLiveActivities[index] = content
        } else {
            activeLiveActivities.append(content)
        }
        sortActiveLiveActivitiesByPriority()

        isRestoringLiveActivity = true
        performTransition(
            hide: { [weak self] in
                guard let self else { return }
                self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                    self.notchModel.isExpanded = false
                    self.notchModel.isLiveActivityExpanded = false
                    self.notchModel.liveActivityContent = nil
                    self.notchModel.secondaryLiveActivityContent = nil
                }
                self.isRestoringLiveActivity = false
            },
            show: { [weak self] in
                guard let self else { return }
                self.activeShowAnimation = self.animations.showLiveActivity
                withAnimation(self.animations.showLiveActivity) {
                    self.notchModel.liveActivityContent = self.highestPriorityVisibleActivity
                    self.syncSecondaryLiveActivity()
                }
            }
        )
    }

    private func processQueue() {
        guard queueTask == nil, !eventQueue.isEmpty else { return }

        queueTask = Task { [weak self] in
            defer { self?.queueTask = nil }
            guard let self else { return }

            while !Task.isCancelled && !self.eventQueue.isEmpty {
                let state = self.eventQueue.removeFirst()
                await self.executeState(state)

                guard !Task.isCancelled, !self.eventQueue.isEmpty else { break }

                if self.queueDelay > 0 {
                    try? await Task.sleep(for: .seconds(self.queueDelay))
                }
            }
        }
    }

    private func executeState(_ state: NotchState) async {
        if case .hide = state {
            transitionTask?.cancel()
            await transitionTask?.value
        } else if let currentTransition = transitionTask {
            await currentTransition.value
        }

        guard !Task.isCancelled else { return }

        switch state {
        case .showLiveActivity(let content):
            dismissedLiveActivityIDs.removeAll(where: { $0 == content.id })
            let bestVisible = highestPriorityVisibleActivity

            if bestVisible?.id == notchModel.liveActivityContent?.id {
                if let bestVisible {
                    withAnimation(animations.updateContent) {
                        notchModel.liveActivityContent = bestVisible
                        notchModel.updateToken = UUID()
                        syncSecondaryLiveActivity()
                    }
                }
                return
            }

            await showLiveContentTransition(bestVisible)

        case .hideLiveActivity(let id):
            if suspendedActivity?.id == id {
                suspendedActivity = nil
            }
            if notchModel.liveActivityContent?.id == id {
                await showLiveContentTransition(highestPriorityVisibleActivity)
            }

        case .dismissLiveActivity(let id):
            if notchModel.liveActivityContent?.id == id {
                await showLiveContentTransition(highestPriorityVisibleActivity)
                return
            }

            if let secondary = activeLiveActivities.first(where: { $0.id == id }) {
                if secondary.isRestorable {
                    lastDismissedContent = .live(secondary)
                }
                recordDismissedLiveActivity(id: id)

                if notchModel.liveActivityContent != nil {
                    performTransition(
                        hide: { [weak self] in
                            guard let self else { return }
                            self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                                self.notchModel.isLiveActivityExpanded = false
                                self.notchModel.liveActivityContent = nil
                                self.notchModel.secondaryLiveActivityContent = nil
                            }
                        },
                        show: { [weak self] in
                            guard let self else { return }
                            self.activeShowAnimation = self.animations.showLiveActivity
                withAnimation(self.animations.showLiveActivity) {
                                self.notchModel.liveActivityContent = self.highestPriorityVisibleActivity
                                self.syncSecondaryLiveActivity()
                            }
                        }
                    )
                    await transitionTask?.value
                } else {
                    withAnimation(animations.hideLiveActivity) {
                        syncSecondaryLiveActivity()
                    }
                }
            }

        case .showTemporaryNotification(let content, let duration):
            if notchModel.temporaryNotificationContent?.id == content.id {
                currentTemporaryNotificationDuration = duration
                withAnimation(animations.updateContent) {
                    notchModel.temporaryNotificationContent = content
                    notchModel.updateToken = UUID()
                }
                if !notchModel.isLiveActivityExpanded {
                    restartTemporaryTimer(duration: duration)
                }
            } else {
                await showTemporaryTransition(content, duration: duration)
            }

        case .hide:
            await hideAllTransition()
        }
    }

    private func performTransition(
        customDelay: TimeInterval? = nil,
        hide: @escaping @MainActor () -> Void,
        show: @escaping @MainActor () -> Void
    ) {
        transitionTask?.cancel()
        let delay = max(0, customDelay ?? hideDelay)

        transitionTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.isTransitioning = false
                self.transitionTask = nil
            }

            self.isTransitioning = true
            hide()

            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
            }

            guard !Task.isCancelled else { return }
            show()
        }
    }

    private func showLiveContentTransition(_ content: NotchContentProtocol?) async {
        if notchModel.temporaryNotificationContent != nil {
            suspendedActivity = content
            return
        }

        if notchModel.liveActivityContent?.id == content?.id {
            return
        }

        let wasEmpty = notchModel.content == nil
        performTransition(
            customDelay: wasEmpty ? 0.0 : nil,
            hide: { [weak self] in
                guard let self else { return }
                self.activeHideAnimation = self.animations.collapseLiveActivity
                    withAnimation(self.animations.collapseLiveActivity) {
                    self.notchModel.isLiveActivityExpanded = false
                    self.notchModel.liveActivityContent = nil
                    self.notchModel.secondaryLiveActivityContent = nil
                }
            },
            show: { [weak self] in
                guard let self else { return }
                let showAnim = self.animations.showLiveActivity
                self.activeShowAnimation = showAnim
                withAnimation(showAnim) {
                    self.notchModel.liveActivityContent = self.highestPriorityVisibleActivity
                    self.syncSecondaryLiveActivity()
                }
            }
        )
        await transitionTask?.value
    }

    private func showTemporaryTransition(_ content: NotchContentProtocol, duration: TimeInterval) async {
        let wasEmpty = notchModel.content == nil
        performTransition(
            customDelay: wasEmpty ? 0.0 : nil,
            hide: { [weak self] in
                guard let self else { return }
                self.cancelTemporary()

                let anim = self.notchModel.isLiveActivityExpanded
                    ? self.animations.collapseLiveActivity
                    : (self.notchModel.temporaryNotificationContent != nil ? self.animations.hideTemporary : self.animations.hideLiveActivity)

                self.activeHideAnimation = anim
                    withAnimation(anim) {
                    if self.notchModel.liveActivityContent != nil {
                        self.suspendedActivity = self.notchModel.liveActivityContent
                        self.notchModel.isLiveActivityExpanded = false
                        self.notchModel.liveActivityContent = nil
                    }
                    self.notchModel.secondaryLiveActivityContent = nil
                    self.notchModel.temporaryNotificationContent = nil
                }
            },
            show: { [weak self] in
                guard let self else { return }
                let showAnim = self.animations.showTemporary
                self.activeShowAnimation = showAnim
                withAnimation(showAnim) {
                    self.notchModel.temporaryNotificationContent = content
                }
                self.currentTemporaryNotificationDuration = duration

                if !duration.isInfinite {
                    self.restartTemporaryTimer(duration: duration)
                }
            }
        )
        await transitionTask?.value
    }

    private func hideAllTransition() async {
        performTransition(
            hide: { [weak self] in
                guard let self else { return }
                let anim = self.notchModel.isLiveActivityExpanded
                    ? self.animations.collapseLiveActivity
                    : (self.notchModel.temporaryNotificationContent != nil ? self.animations.hideTemporary : self.animations.hideLiveActivity)

                self.activeHideAnimation = anim
                    withAnimation(anim) {
                    self.notchModel.isLiveActivityExpanded = false
                    self.notchModel.temporaryNotificationContent = nil
                    self.notchModel.liveActivityContent = nil
                    self.notchModel.secondaryLiveActivityContent = nil
                    self.suspendedActivity = nil
                    self.currentTemporaryNotificationDuration = nil
                }
            },
            show: {}
        )
        await transitionTask?.value
    }

    private func updateLiveActivityStack(with content: NotchContentProtocol) {
        if let index = activeLiveActivities.firstIndex(where: { $0.stackID == content.stackID }) {
            activeLiveActivities[index] = content
        } else {
            activeLiveActivities.append(content)
        }

        sortActiveLiveActivitiesByPriority()
        syncSecondaryLiveActivity()
    }

    private func syncSecondaryLiveActivity() {
        guard notchModel.temporaryNotificationContent == nil,
              let primaryID = notchModel.liveActivityContent?.id else {
            notchModel.secondaryLiveActivityContent = nil
            return
        }

        notchModel.secondaryLiveActivityContent = activeLiveActivities.first {
            $0.id != primaryID &&
            $0.supportsMinimalPresentation &&
            !dismissedLiveActivityIDs.contains($0.id)
        }
    }

    private func sortActiveLiveActivitiesByPriority() {
        activeLiveActivities.sort { lhs, rhs in
            if lhs.priority == rhs.priority {
                return lhs.id < rhs.id
            }
            return lhs.priority > rhs.priority
        }
    }

    private func cancelTemporary() {
        temporaryTask?.cancel()
        temporaryTask = nil
    }

    private func restartTemporaryTimer(duration: TimeInterval) {
        cancelTemporary()

        guard !notchModel.isLiveActivityExpanded else { return }
        if duration.isInfinite { return }

        let timerID = UUID()
        temporaryTimerID = timerID

        temporaryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, let self else { return }
            guard self.temporaryTimerID == timerID,
                  !self.notchModel.isLiveActivityExpanded else { return }
            self.hideTemporaryNotification()
        }
    }
}

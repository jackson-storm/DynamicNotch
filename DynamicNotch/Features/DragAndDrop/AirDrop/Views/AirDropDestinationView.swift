//
//  AirDropDestinationView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 3/24/26.
//

import SwiftUI
import UniformTypeIdentifiers
internal import AppKit

struct DragAndDropDestinationView: NSViewRepresentable {
    @Binding var isTargeted: Bool
    @Binding var targetedDropTarget: DragAndDropTarget?
    
    let mode: DragAndDropActivityMode
    let onDropPasteboard: (DragAndDropTarget, NSPasteboard) -> Bool

    func makeNSView(context: Context) -> DragAndDropView {
        let view = DragAndDropView()
        view.mode = mode
        view.onTargetedChange = { isTargeted in
            DispatchQueue.main.async {
                if self.isTargeted != isTargeted {
                    self.isTargeted = isTargeted
                }
            }
        }
        view.onTargetedDropTargetChange = { target in
            DispatchQueue.main.async {
                if self.targetedDropTarget != target {
                    self.targetedDropTarget = target
                }
            }
        }
        view.onDropPasteboard = onDropPasteboard
        return view
    }

    func updateNSView(_ nsView: DragAndDropView, context: Context) {
        nsView.mode = mode
        nsView.onTargetedChange = { isTargeted in
            DispatchQueue.main.async {
                if self.isTargeted != isTargeted {
                    self.isTargeted = isTargeted
                }
            }
        }
        nsView.onTargetedDropTargetChange = { target in
            DispatchQueue.main.async {
                if self.targetedDropTarget != target {
                    self.targetedDropTarget = target
                }
            }
        }
        nsView.onDropPasteboard = onDropPasteboard
    }
}

final class DragAndDropView: NSView {
    var mode: DragAndDropActivityMode = .airDrop
    var onTargetedChange: (Bool) -> Void = { _ in }
    var onTargetedDropTargetChange: (DragAndDropTarget?) -> Void = { _ in }
    var onDropPasteboard: (DragAndDropTarget, NSPasteboard) -> Bool = { _, _ in false }

    private var workspaceObserver: NSObjectProtocol?
    private var screenUnlockObserver: NSObjectProtocol?
    private var isDragSessionActive = false
    private weak var registeredWindow: NSWindow?

    private static let supportedDragTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        .URL,
        NSPasteboard.PasteboardType(UTType.data.identifier)
    ]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerTypes()
        setupNotificationObservers()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        removeNotificationObservers()
    }

    func registerTypes(force: Bool = false) {
        guard !isDragSessionActive else { return }

        if force {
            unregisterDraggedTypes()
            registerForDraggedTypes(Self.supportedDragTypes)
            window?.registerForDraggedTypes(Self.supportedDragTypes)
            registeredWindow = window
            return
        }

        let currentTypes = Set(registeredDraggedTypes)
        let desiredTypes = Set(Self.supportedDragTypes)
        if currentTypes != desiredTypes {
            registerForDraggedTypes(Self.supportedDragTypes)
        }

        if let window, registeredWindow !== window {
            window.registerForDraggedTypes(Self.supportedDragTypes)
            registeredWindow = window
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            registerTypes()
        }
    }

    private func setupNotificationObservers() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.registerTypes(force: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.registerTypes(force: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                self?.registerTypes(force: true)
            }
        }

        screenUnlockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.registerTypes(force: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.registerTypes(force: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                self?.registerTypes(force: true)
            }
        }
    }

    private func removeNotificationObservers() {
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            workspaceObserver = nil
        }
        if let observer = screenUnlockObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            screenUnlockObserver = nil
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        switch NSApp.currentEvent?.type {
        case .leftMouseDown,
             .leftMouseUp,
             .rightMouseDown,
             .rightMouseUp,
             .otherMouseDown,
             .otherMouseUp,
             .scrollWheel,
             .swipe,
             .gesture,
             .magnify,
             .rotate,
             .beginGesture,
             .endGesture,
             .smartMagnify,
             .mouseMoved,
             .mouseEntered,
             .mouseExited,
             .cursorUpdate:
            return nil
        default:
            return super.hitTest(point)
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingPasteboard.isFileTrayLocalDrag == false,
              sender.draggingPasteboard.containsAirDropFiles else {
            isDragSessionActive = false
            onTargetedChange(false)
            onTargetedDropTargetChange(nil)
            return []
        }

        isDragSessionActive = true
        onTargetedChange(true)
        let target = dropTarget(for: sender)
        onTargetedDropTargetChange(target)
        return target?.acceptsDrop == true ? .copy : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingPasteboard.isFileTrayLocalDrag == false,
              sender.draggingPasteboard.containsAirDropFiles else {
            isDragSessionActive = false
            onTargetedChange(false)
            onTargetedDropTargetChange(nil)
            return []
        }

        isDragSessionActive = true
        onTargetedChange(true)
        let target = dropTarget(for: sender)
        onTargetedDropTargetChange(target)
        return target?.acceptsDrop == true ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isDragSessionActive = false
        onTargetedChange(false)
        onTargetedDropTargetChange(nil)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        sender.draggingPasteboard.isFileTrayLocalDrag == false &&
        sender.draggingPasteboard.containsAirDropFiles &&
        dropTarget(for: sender)?.acceptsDrop == true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard sender.draggingPasteboard.isFileTrayLocalDrag == false,
              sender.draggingPasteboard.containsAirDropFiles,
              let target = dropTarget(for: sender) else {
            isDragSessionActive = false
            onTargetedDropTargetChange(nil)
            return false
        }

        let result = onDropPasteboard(target, sender.draggingPasteboard)
        isDragSessionActive = false
        onTargetedChange(false)
        onTargetedDropTargetChange(nil)
        return result
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        isDragSessionActive = false
        onTargetedChange(false)
        onTargetedDropTargetChange(nil)
    }

    private func dropTarget(for sender: NSDraggingInfo) -> DragAndDropTarget? {
        let location = convert(sender.draggingLocation, from: nil)
        return mode.targets.first { targetDropZoneRect(for: $0).contains(location) }
    }

    private func targetDropZoneRect(for target: DragAndDropTarget) -> NSRect {
        let targets = mode.targets
        guard let index = targets.firstIndex(of: target) else {
            return .null
        }

        guard targets.count > 1 else {
            return outerDropZoneRect
        }

        let spacing: CGFloat = 12
        let spacingWidth = spacing * CGFloat(targets.count - 1)
        let itemWidth = max((outerDropZoneRect.width - spacingWidth) / CGFloat(targets.count), 0)
        let xOffset = CGFloat(index) * (itemWidth + spacing)

        return NSRect(
            x: outerDropZoneRect.minX + xOffset,
            y: outerDropZoneRect.minY,
            width: itemWidth,
            height: outerDropZoneRect.height
        )
    }

    private var outerDropZoneRect: NSRect {
        let width = max(bounds.width - (36 * 2), 0)
        let height = min(90, bounds.height)

        return NSRect(
            x: 36,
            y: 12,
            width: width,
            height: height
        )
    }
}

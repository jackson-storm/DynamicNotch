internal import AppKit
import Darwin
import Foundation
import Combine
import AVFoundation

final class ScreenshotMonitorService {
    var onScreenshotCaptured: ((NSImage, NSImage, URL?, String) -> Void)?
    var onScreenRecordingCaptured: ((URL, NSImage, String) -> Void)?
    
    private(set) var userTargetDirectoryURL: URL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
    
    private var originalScreenshotLocation: String?
    private var fileWatcherTimer: Timer?
    private var directoryWatchers: [DispatchSourceFileSystemObject] = []
    private var watchedFileDescriptors: [CInt] = []
    private var cachedStagingDirectoryURL: URL?
    private var cachedRecordingTargetDirectoryURL: URL?
    private let scanQueue = DispatchQueue(label: "com.dynamicnotch.screenshot.monitor", qos: .utility)
    private var isScanScheduled = false
    private var isScanningInBackground = false
    private var knownFilePaths = Set<String>()
    private(set) var decodingPaths = Set<String>()
    private var failedDecodePaths = Set<String>()
    private let stagingDirectoryOverride: URL?
    private var isMonitoring = false
    private let fileManager = FileManager.default
    
    init(stagingDirectoryURL: URL? = nil) {
        self.stagingDirectoryOverride = stagingDirectoryURL
    }
    
    deinit {
        stopMonitoring()
    }
    
    func startMonitoring(disableSystemThumbnail: Bool = true) {
        guard !isMonitoring else { return }
        isMonitoring = true
        
        self.originalScreenshotLocation = Self.getSystemScreenshotLocation()
        self.userTargetDirectoryURL = computeUserTargetDirectoryURL()
        
        let stagingDir = rawStagingDirectoryURL()
        try? fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        self.cachedStagingDirectoryURL = stagingDir
        self.cachedRecordingTargetDirectoryURL = computeScreenRecordingTargetDirectoryURL()
        
        Self.setSystemScreenshotLocation(stagingDir.path)
        
        if disableSystemThumbnail {
            Self.setSystemFloatingThumbnailEnabled(false)
        }
        
        primeBaseline()
        startDirectoryWatchers()
        
        // Low-frequency fallback timer (2.0s with tolerance) only to retry files still being written.
        let timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.scheduleScan()
        }
        timer.tolerance = 0.5
        fileWatcherTimer = timer
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false
        fileWatcherTimer?.invalidate()
        fileWatcherTimer = nil
        stopDirectoryWatchers()
        cachedStagingDirectoryURL = nil
        cachedRecordingTargetDirectoryURL = nil
        
        Self.setSystemScreenshotLocation(originalScreenshotLocation)
    }

    private func startDirectoryWatchers() {
        stopDirectoryWatchers()

        var dirsToWatch: [URL] = []
        if let stagingDir = cachedStagingDirectoryURL {
            dirsToWatch.append(stagingDir)
        }
        if let targetDir = cachedRecordingTargetDirectoryURL,
           targetDir != cachedStagingDirectoryURL {
            dirsToWatch.append(targetDir)
        }

        for dir in dirsToWatch {
            let fd = open(dir.path, O_EVTONLY)
            guard fd != -1 else { continue }

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .extend, .rename, .delete],
                queue: scanQueue
            )
            source.setEventHandler { [weak self] in
                DispatchQueue.main.async {
                    self?.scheduleScan()
                }
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            watchedFileDescriptors.append(fd)
            directoryWatchers.append(source)
        }
    }

    private func stopDirectoryWatchers() {
        for source in directoryWatchers {
            source.cancel()
        }
        directoryWatchers.removeAll()
        watchedFileDescriptors.removeAll()
    }

    private func scheduleScan() {
        guard isMonitoring, !isScanScheduled else { return }
        isScanScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            self.isScanScheduled = false
            guard self.isMonitoring else { return }
            self.scanNow()
        }
    }
    
    func rawStagingDirectoryURL() -> URL {
        if let stagingDirectoryOverride {
            return stagingDirectoryOverride
        }
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        return caches.appendingPathComponent("com.Jackson.DynamicNotch/RawScreenshots")
    }
    
    private func computeUserTargetDirectoryURL() -> URL {
        if let customPath = UserDefaults.standard.string(forKey: "settings.screenshot.savePath"), !customPath.isEmpty {
            let expanded = (customPath as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        }
        let desktop = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        guard let original = originalScreenshotLocation, !original.isEmpty else {
            return desktop
        }
        let expanded = (original as NSString).expandingTildeInPath
        if expanded.contains("com.Jackson.DynamicNotch") || expanded.contains("RawScreenshots") {
            return desktop
        }
        return URL(fileURLWithPath: expanded)
    }
    
    private func computeScreenRecordingTargetDirectoryURL() -> URL {
        if let customPath = UserDefaults.standard.string(forKey: "settings.screenRecording.savePath"), !customPath.isEmpty {
            let expanded = (customPath as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        }
        return computeUserTargetDirectoryURL()
    }
    
    private nonisolated static func uniqueURL(for targetURL: URL, using fileManager: FileManager) -> URL {
        guard fileManager.fileExists(atPath: targetURL.path) else { return targetURL }

        let dir = targetURL.deletingLastPathComponent()
        let ext = targetURL.pathExtension
        let baseName = targetURL.deletingPathExtension().lastPathComponent

        var counter = 1
        var candidateURL = targetURL
        while fileManager.fileExists(atPath: candidateURL.path) {
            let newName = ext.isEmpty ? "\(baseName) (\(counter))" : "\(baseName) (\(counter)).\(ext)"
            candidateURL = dir.appendingPathComponent(newName)
            counter += 1
        }
        return candidateURL
    }
    
    private func primeBaseline() {
        let dir = cachedStagingDirectoryURL ?? rawStagingDirectoryURL()
        if let urls = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for url in urls {
                knownFilePaths.insert(url.path)
            }
        }

        let targetDir = cachedRecordingTargetDirectoryURL ?? computeScreenRecordingTargetDirectoryURL()
        if let urls = try? fileManager.contentsOfDirectory(at: targetDir, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            for url in urls {
                knownFilePaths.insert(url.path)
            }
        }
    }
    
    private nonisolated struct BackgroundScanResult: Sendable {
        var newlyKnownPaths: [String] = []
        var clearedFailedDecodePaths: [String] = []
        var screenshotCandidate: URL? = nil
        var movedRecordings: [(sourcePath: String, destinationURL: URL, filename: String)] = []
        var targetRecordings: [(url: URL, filename: String)] = []
    }

    private nonisolated static func collectStagingEntries(
        stagingDir: URL,
        targetDir: URL,
        knownFilePaths: Set<String>,
        decodingPaths: Set<String>,
        failedDecodePaths: Set<String>,
        fileManager: FileManager = FileManager()
    ) -> BackgroundScanResult {
        var result = BackgroundScanResult()
        guard let urls = try? fileManager.contentsOfDirectory(
            at: stagingDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return result }

        let now = Date()
        var imageCandidates: [URL] = []
        for url in urls {
            let path = url.path
            guard !knownFilePaths.contains(path), !decodingPaths.contains(path) else { continue }

            let filename = url.lastPathComponent
            let lower = filename.lowercased()

            if lower.hasSuffix(".mov") || lower.hasSuffix(".mp4") || lower.contains("screen recording") || lower.contains("запись экрана") {
                guard let resourceValues = try? url.resourceValues(forKeys: [.isRegularFileKey]),
                      resourceValues.isRegularFile == true else { continue }

                try? fileManager.createDirectory(at: targetDir, withIntermediateDirectories: true)
                let destinationURL = uniqueURL(for: targetDir.appendingPathComponent(filename), using: fileManager)
                do {
                    try fileManager.moveItem(at: url, to: destinationURL)
                    result.movedRecordings.append((sourcePath: path, destinationURL: destinationURL, filename: filename))
                } catch {
                    // File might be currently open/being written by screencapture, try again on next timer tick
                }
                continue
            }

            guard let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let modDate = resourceValues.contentModificationDate,
                  now.timeIntervalSince(modDate) < 10.0 else {
                result.newlyKnownPaths.append(path)
                result.clearedFailedDecodePaths.append(path)
                continue
            }

            if lower.contains("screenshot") || lower.contains("скриншот") || lower.hasSuffix(".png") || lower.hasSuffix(".jpg") {
                imageCandidates.append(url)
            }
        }

        // A file that failed to decode is retried only when no other new file is waiting. Thus, it
        // cannot delay the next screenshot while it waits for the age check to retire it.
        result.screenshotCandidate = imageCandidates.first(where: { !failedDecodePaths.contains($0.path) }) ?? imageCandidates.first
        return result
    }

    private nonisolated static func collectTargetRecordings(
        targetDir: URL,
        stagingDir: URL,
        knownFilePaths: Set<String>,
        fileManager: FileManager = FileManager()
    ) -> (newlyKnownPaths: [String], targetRecordings: [(url: URL, filename: String)]) {
        guard targetDir != stagingDir else { return ([], []) }
        guard let urls = try? fileManager.contentsOfDirectory(
            at: targetDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return ([], []) }

        let now = Date()
        var newlyKnown: [String] = []
        var recordings: [(url: URL, filename: String)] = []
        for url in urls {
            let path = url.path
            guard !knownFilePaths.contains(path) else { continue }

            let filename = url.lastPathComponent
            let lower = filename.lowercased()
            guard lower.hasSuffix(".mov") || lower.hasSuffix(".mp4") || lower.contains("screen recording") || lower.contains("запись экрана") else {
                continue
            }

            guard let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
                  resourceValues.isRegularFile == true,
                  let modDate = resourceValues.contentModificationDate,
                  now.timeIntervalSince(modDate) < 15.0 else {
                newlyKnown.append(path)
                continue
            }

            // Ensure the file is not currently locked/open for exclusive writing
            guard let fileHandle = try? FileHandle(forReadingFrom: url) else {
                continue
            }
            try? fileHandle.close()

            recordings.append((url: url, filename: filename))
        }

        return (newlyKnown, recordings)
    }

    private func applyScanResult(_ result: BackgroundScanResult) {
        for path in result.newlyKnownPaths {
            knownFilePaths.insert(path)
        }
        for path in result.clearedFailedDecodePaths {
            failedDecodePaths.remove(path)
        }
        for recording in result.movedRecordings {
            knownFilePaths.insert(recording.sourcePath)
            knownFilePaths.insert(recording.destinationURL.path)
            let destinationURL = recording.destinationURL
            let filename = recording.filename
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let thumbnail = Self.generateVideoThumbnail(for: destinationURL) ?? NSWorkspace.shared.icon(forFile: destinationURL.path)
                DispatchQueue.main.async {
                    self?.onScreenRecordingCaptured?(destinationURL, thumbnail, filename)
                }
            }
        }
        for recording in result.targetRecordings {
            knownFilePaths.insert(recording.url.path)
            let url = recording.url
            let filename = recording.filename
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let thumbnail = Self.generateVideoThumbnail(for: url) ?? NSWorkspace.shared.icon(forFile: url.path)
                DispatchQueue.main.async {
                    self?.onScreenRecordingCaptured?(url, thumbnail, filename)
                }
            }
        }
        if let url = result.screenshotCandidate,
           !knownFilePaths.contains(url.path),
           !decodingPaths.contains(url.path) {
            startDecoding(url)
        }
    }

    func scanNow() {
        guard !isScanningInBackground else { return }
        isScanningInBackground = true

        let stagingDir = cachedStagingDirectoryURL ?? rawStagingDirectoryURL()
        let targetDir = cachedRecordingTargetDirectoryURL ?? computeScreenRecordingTargetDirectoryURL()
        let knownSnapshot = knownFilePaths
        let decodingSnapshot = decodingPaths
        let failedSnapshot = failedDecodePaths

        scanQueue.async { [weak self] in
            let fm = FileManager()
            var result = Self.collectStagingEntries(
                stagingDir: stagingDir,
                targetDir: targetDir,
                knownFilePaths: knownSnapshot,
                decodingPaths: decodingSnapshot,
                failedDecodePaths: failedSnapshot,
                fileManager: fm
            )
            let targetResult = Self.collectTargetRecordings(
                targetDir: targetDir,
                stagingDir: stagingDir,
                knownFilePaths: knownSnapshot,
                fileManager: fm
            )
            result.newlyKnownPaths.append(contentsOf: targetResult.newlyKnownPaths)
            result.targetRecordings.append(contentsOf: targetResult.targetRecordings)

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isScanningInBackground = false
                self.applyScanResult(result)
            }
        }
    }

    func scanForNewScreenshots() {
        let stagingDir = cachedStagingDirectoryURL ?? rawStagingDirectoryURL()
        let targetDir = cachedRecordingTargetDirectoryURL ?? computeScreenRecordingTargetDirectoryURL()
        let result = Self.collectStagingEntries(
            stagingDir: stagingDir,
            targetDir: targetDir,
            knownFilePaths: knownFilePaths,
            decodingPaths: decodingPaths,
            failedDecodePaths: failedDecodePaths,
            fileManager: fileManager
        )
        applyScanResult(result)
    }

    private func startDecoding(_ url: URL) {
        let path = url.path
        let filename = url.lastPathComponent
        decodingPaths.insert(path)
        let previewMaxPixelSize = ScreenshotImageLoader.previewMaxPixelSize
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let loaded = ScreenshotImageLoader.load(contentsOf: url, previewMaxPixelSize: previewMaxPixelSize)
            DispatchQueue.main.async {
                guard let self else { return }
                self.decodingPaths.remove(path)
                guard let loaded else {
                    self.failedDecodePaths.insert(path)
                    return
                }
                self.failedDecodePaths.remove(path)
                self.knownFilePaths.insert(path)
                self.onScreenshotCaptured?(loaded.image, loaded.preview, url, filename)
            }
        }
    }


    static func generateVideoThumbnail(for url: URL) -> NSImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 800, height: 800)

        let times = [
            CMTime(seconds: 0.5, preferredTimescale: 600),
            CMTime.zero,
            CMTime(seconds: 0.1, preferredTimescale: 600)
        ]

        for time in times {
            if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
                return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
            }
        }

        return nil
    }
    
    func markPathAsKnown(_ path: String) {
        knownFilePaths.insert(path)
    }
    
    /// Configures system preference to hide or show the default floating screenshot thumbnail in the bottom-right corner of macOS.
    static func setSystemFloatingThumbnailEnabled(_ enabled: Bool) {
        let key = "show-thumbnail" as CFString
        let domain = "com.apple.screencapture" as CFString
        CFPreferencesSetValue(key, enabled as CFBoolean, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesAppSynchronize(domain)
    }
    
    static func getSystemScreenshotLocation() -> String? {
        let key = "location" as CFString
        let domain = "com.apple.screencapture" as CFString
        return CFPreferencesCopyAppValue(key, domain) as? String
    }
    
    static func setSystemScreenshotLocation(_ path: String?) {
        let key = "location" as CFString
        let domain = "com.apple.screencapture" as CFString
        if let path = path {
            let expanded = (path as NSString).expandingTildeInPath
            CFPreferencesSetValue(key, expanded as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        } else {
            CFPreferencesSetValue(key, nil, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        CFPreferencesAppSynchronize(domain)
        
        let task = Process()
        task.launchPath = "/usr/bin/killall"
        task.arguments = ["SystemUIServer"]
        try? task.run()
    }
}

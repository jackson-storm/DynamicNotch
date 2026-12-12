//
//  DownloadNotchView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI

struct DownloadNotchView: NotchCompactView {
    @Environment(\.isNotchlessScreen) private var isNotchlessScreen
    
    @ObservedObject var downloadViewModel: DownloadViewModel
    @ObservedObject var settings: MediaAndFilesSettingsStore

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 12 }
    var compactTrailingPadding: CGFloat? { isNotchlessScreen ? trailingPadding : 14 }
    
    var compactLeading: some View {
        image
    }

    var compactTrailing: some View {
        indicator
    }

    var minimal: some View {
        DownloadProgressIndicatorView(
            progress: download?.progress ?? 0.08,
            indicatorStyle: .circle,
            barWidth: 34,
            barHeight: 4,
            circleSize: 18,
            circleLineWidth: 2.8,
            percentFontSize: 12
        )
    }
    
    @ViewBuilder
    private var image: some View {
        if let url = download?.url {
            DownloadFileThumbnailView(url: url, size: isNotchlessScreen ? 20 : 25)
        } else {
            Image(systemName: "document.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
    
    private var indicator: some View {
        if settings.downloadsProgressIndicatorStyle == .circle {
            DownloadProgressIndicatorView(
                progress: download?.progress ?? 0.08,
                indicatorStyle: indicatorStyle,
                barWidth: 34,
                barHeight: 4,
                circleSize: 18,
                circleLineWidth: 3,
                percentFontSize: 14
            )
        } else {
            DownloadProgressIndicatorView(
                progress: download?.progress ?? 0.08,
                indicatorStyle: indicatorStyle,
                barWidth: 34,
                barHeight: 4,
                circleSize: isNotchlessScreen ? 16 : 18,
                circleLineWidth: 3,
                percentFontSize: 14
            )
        }
    }
    
    private static let byteCountFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter
    }()
    
    private var download: DownloadModel? {
        downloadViewModel.primaryDownload
    }
    
    private var indicatorStyle: DownloadProgressIndicatorStyle {
        settings.downloadsProgressIndicatorStyle
    }
    
    private var trailingPadding: CGFloat {
        switch settings.downloadsProgressIndicatorStyle {
        case .percent:
            6
        case .circle:
            5
        }
    }
}

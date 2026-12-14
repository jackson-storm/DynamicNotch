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
    
    @ViewBuilder
    var compactLeading: some View {
        if let download {
            DownloadFileThumbnailView(url: download.url, size: isNotchlessScreen ? 20 : 25)
        }
    }

    @ViewBuilder
    var compactTrailing: some View {
        if let download {
            DownloadProgressIndicatorView(
                progress: download.progress,
                indicatorStyle: indicatorStyle,
                barWidth: 34,
                barHeight: 4,
                circleSize: isNotchlessScreen && indicatorStyle == .percent ? 16 : 18,
                circleLineWidth: 3,
                percentFontSize: 14
            )
        }
    }

    @ViewBuilder
    var minimal: some View {
        if let download {
            DownloadProgressIndicatorView(
                progress: download.progress,
                indicatorStyle: .circle,
                barWidth: 34,
                barHeight: 4,
                circleSize: 18,
                circleLineWidth: 2.8,
                percentFontSize: 12
            )
        }
    }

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

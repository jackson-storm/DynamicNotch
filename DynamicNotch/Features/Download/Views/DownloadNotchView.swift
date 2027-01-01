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

    var compactLeadingPadding: CGFloat? { isNotchlessScreen ? 7 : 18 }
    var compactTrailingPadding: CGFloat? { trailingPadding }
    
    @ViewBuilder
    var compactLeading: some View {
        if let download {
            DownloadFileThumbnailView(url: download.url, size: isNotchlessScreen ? 20 : 22)
        } else {
            Image(systemName: "arrow.down.document.fill")
                .font(.system(size: isNotchlessScreen ? 16 : 18))
                .foregroundStyle(.white)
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
                circleSize: CircleIndicatorMetrics.compactSize(isNotchlessScreen: isNotchlessScreen),
                circleLineWidth: CircleIndicatorMetrics.compactLineWidth,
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
                circleSize: CircleIndicatorMetrics.compactSize(isNotchlessScreen: true),
                circleLineWidth: CircleIndicatorMetrics.compactLineWidth,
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
            isNotchlessScreen ? 7 : 19
        case .circle:
            CircleIndicatorMetrics.compactTrailingPadding(isNotchlessScreen: isNotchlessScreen)
        }
    }
}

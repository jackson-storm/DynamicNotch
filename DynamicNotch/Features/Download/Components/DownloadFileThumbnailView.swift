//
//  DownloadFileThumbnailView.swift
//  DynamicNotch
//
//  Created by Евгений Петрукович on 4/14/26.
//

import SwiftUI
import QuickLookThumbnailing

struct DownloadFileThumbnailView: View {
    let url: URL
    let size: CGFloat
    
    @State private var thumbnailImage: NSImage?

    private static var fallbackIconCache: [String: NSImage] = [:]

    private var fallbackIcon: NSImage {
        let key = "\(url.path)|\(Int(size))"
        if let cached = Self.fallbackIconCache[key] {
            return cached
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = CGSize(width: size, height: size)
        if Self.fallbackIconCache.count > 64 {
            Self.fallbackIconCache.removeAll(keepingCapacity: true)
        }
        Self.fallbackIconCache[key] = icon
        return icon
    }

    var body: some View {
        Group {
            if let thumbnailImage {
                Image(nsImage: thumbnailImage)
                    .resizable()
            } else {
                Image(nsImage: fallbackIcon)
                    .resizable()
            }
        }
        .frame(width: size, height: size)
        .task(id: url.path) {
            loadThumbnailIfNeeded()
        }
    }

    private func loadThumbnailIfNeeded() {
        guard thumbnailImage == nil else { return }

        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: size, height: size),
            scale: scale,
            representationTypes: .thumbnail
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            guard let representation else { return }

            DispatchQueue.main.async {
                thumbnailImage = representation.nsImage
            }
        }
    }
}

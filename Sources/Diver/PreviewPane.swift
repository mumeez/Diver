import SwiftUI
import AppKit
import AVKit
import ImageIO
import QuickLookThumbnailing
import Quartz

@Observable
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private(set) var images: [URL: NSImage] = [:]
    @ObservationIgnored private var insertionOrder: [URL] = []
    @ObservationIgnored private var inFlight: Set<URL> = []

    func cachedThumbnail(for url: URL) -> NSImage? {
        images[url]
    }

    func loadThumbnailIfNeeded(for url: URL, size: CGFloat = 160) {
        guard images[url] == nil, !inFlight.contains(url) else { return }
        inFlight.insert(url)

        let scale = NSScreen.main?.backingScaleFactor ?? 2.0
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: size, height: size),
            scale: scale,
            representationTypes: .thumbnail
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] representation, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.inFlight.remove(url)
                if let cgImage = representation?.cgImage {
                    let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
                    if self.images[url] == nil {
                        self.insertionOrder.append(url)
                    }
                    self.images[url] = nsImage
                    if self.insertionOrder.count > 400 {
                        let evictCount = 100
                        let toEvict = self.insertionOrder.prefix(evictCount)
                        for oldURL in toEvict {
                            self.images.removeValue(forKey: oldURL)
                        }
                        self.insertionOrder.removeFirst(evictCount)
                    }
                }
            }
        }
    }
}

final class QuickLookCoordinator: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = QuickLookCoordinator()
    private var previewURLs: [URL] = []

    func toggle(urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard let panel = QLPreviewPanel.shared() else { return }
        if panel.isVisible {
            panel.orderOut(nil)
            return
        }
        previewURLs = urls
        panel.dataSource = self
        panel.delegate = self
        panel.reloadData()
        panel.makeKeyAndOrderFront(nil)
    }

    func updateIfVisible(urls: [URL]) {
        guard !urls.isEmpty,
              QLPreviewPanel.sharedPreviewPanelExists(),
              let panel = QLPreviewPanel.shared(),
              panel.isVisible else { return }
        previewURLs = urls
        panel.dataSource = self
        panel.reloadData()
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        previewURLs.count
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        guard index >= 0 && index < previewURLs.count else { return nil }
        return previewURLs[index] as NSURL
    }
}

struct PreviewInspectorView: View {
    @Bindable var store: DiverStore
    @State private var loadedImage: NSImage?
    @State private var imageDimensions: String?
    @State private var textSnippet: String?
    @State private var pdfPageCount: Int?
    @State private var folderChildCount: Int?
    @State private var videoPlayer: AVPlayer?
    @State private var activeURL: URL?

    private var item: FileItem? {
        store.focusedPane.primarySelectedItem
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PREVIEW")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(store.theme.textSecondary.opacity(0.85))
                Spacer()
                if let item {
                    Button {
                        QuickLookCoordinator.shared.toggle(urls: [item.url])
                    } label: {
                        Image(systemName: "eye")
                            .font(.caption)
                            .foregroundStyle(store.theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("QuickLook (Space)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(store.theme.surface)

            Rectangle()
                .fill(store.theme.border)
                .frame(height: 1)

            if let item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        previewContent(for: item)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name)
                                .font(.system(.callout, design: .rounded).weight(.semibold))
                                .foregroundStyle(store.theme.textPrimary)
                                .textSelection(.enabled)

                            Text(kindLabel(for: item))
                                .font(.caption2)
                                .foregroundStyle(store.theme.textSecondary)
                        }

                        Divider()
                            .overlay(store.theme.border)

                        VStack(alignment: .leading, spacing: 6) {
                            if item.isDirectory {
                                metadataRow("Contents", folderChildCount.map { "\($0) items" } ?? "—")
                            } else {
                                metadataRow("Size", ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                            }
                            if let dims = imageDimensions {
                                metadataRow("Dimensions", dims)
                            }
                            if let pages = pdfPageCount {
                                metadataRow("Pages", "\(pages)")
                            }
                            metadataRow("Modified", item.modifiedDate.formatted(date: .abbreviated, time: .shortened))
                        }

                        HStack(spacing: 8) {
                            Button {
                                if item.isDirectory {
                                    store.navigateFocused(to: item.url)
                                } else {
                                    NSWorkspace.shared.open(item.url)
                                }
                            } label: {
                                Label("Open", systemImage: "arrow.up.forward.app")
                                    .font(.caption.weight(.medium))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(store.theme.accent)
                                    .foregroundStyle(store.theme.accentForeground)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)

                            Button {
                                FileOps.openInTerminal(url: item.url, preferredApp: store.terminalApp)
                            } label: {
                                Image(systemName: "terminal")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(store.theme.background)
                                    .foregroundStyle(store.theme.textPrimary)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .help("Open in \(store.terminalApp)")
                        }
                    }
                    .padding(12)
                }
            } else {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "sparkles.rectangle.stack")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(store.theme.textSecondary.opacity(0.6))
                    Text("Select a file to preview")
                        .font(.caption)
                        .foregroundStyle(store.theme.textSecondary)
                    Text("Press Space for QuickLook")
                        .font(.caption2)
                        .foregroundStyle(store.theme.textSecondary.opacity(0.65))
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(store.theme.sidebar.opacity(store.windowOpacity))
        .onChange(of: item?.url) { _, newURL in
            loadPreview(for: item, url: newURL)
            if let newURL {
                QuickLookCoordinator.shared.updateIfVisible(urls: [newURL])
            }
        }
        .onAppear {
            loadPreview(for: item, url: item?.url)
        }
        .onDisappear {
            videoPlayer?.pause()
            videoPlayer = nil
        }
    }

    @ViewBuilder
    private func previewContent(for item: FileItem) -> some View {
        if item.isVideo, let player = videoPlayer {
            VideoPlayer(player: player)
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
        } else if (item.isImage || item.isPDF), let img = loadedImage {
            Image(nsImage: img)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
        } else if item.isTextPreviewable, let snippet = textSnippet {
            ScrollView {
                Text(snippet)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(store.theme.textPrimary.opacity(0.9))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 200)
            .padding(8)
            .background(store.theme.background)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(store.theme.background.opacity(0.75))
                    .frame(height: 130)
                DiverFileIcon(item: item, style: store.iconStyle, size: 64, theme: store.theme)
            }
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.theme.border, lineWidth: 1))
        }
    }

    private func metadataRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(store.theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(store.theme.textPrimary)
                .lineLimit(1)
        }
    }

    private func kindLabel(for item: FileItem) -> String {
        if item.isDirectory { return "Folder" }
        if item.fileExtension.isEmpty { return "Document" }
        return "\(item.fileExtension.uppercased()) File"
    }

    private func loadPreview(for item: FileItem?, url: URL?) {
        videoPlayer?.pause()
        videoPlayer = nil
        loadedImage = nil
        imageDimensions = nil
        textSnippet = nil
        pdfPageCount = nil
        folderChildCount = nil
        activeURL = url

        guard let item else { return }

        if item.isVideo {
            let player = AVPlayer(url: item.url)
            videoPlayer = player
            return
        }

        if item.isImage {
            let targetURL = item.url
            DispatchQueue.global(qos: .userInitiated).async {
                var img: NSImage?
                var dims: String?

                if let source = CGImageSourceCreateWithURL(targetURL as CFURL, nil) {
                    if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                       let w = props[kCGImagePropertyPixelWidth] as? Int,
                       let h = props[kCGImagePropertyPixelHeight] as? Int,
                       w > 0, h > 0 {
                        dims = "\(w) × \(h)"
                    }
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 1200
                    ]
                    if let cgImg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                        img = NSImage(cgImage: cgImg, size: NSSize(width: cgImg.width, height: cgImg.height))
                    }
                }

                if img == nil, let fallback = NSImage(contentsOf: targetURL) {
                    img = fallback
                    if dims == nil {
                        if let rep = fallback.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
                            dims = "\(rep.pixelsWide) × \(rep.pixelsHigh)"
                        } else {
                            dims = "\(Int(fallback.size.width)) × \(Int(fallback.size.height))"
                        }
                    }
                }

                guard let finalImg = img else { return }
                DispatchQueue.main.async {
                    guard activeURL == targetURL else { return }
                    loadedImage = finalImg
                    imageDimensions = dims
                }
            }
            return
        }

        if item.isPDF {
            let targetURL = item.url
            DispatchQueue.global(qos: .userInitiated).async {
                let doc = PDFDocument(url: targetURL)
                let pages = doc?.pageCount
                let thumb = doc?.page(at: 0)?.thumbnail(of: CGSize(width: 480, height: 640), for: .mediaBox)
                DispatchQueue.main.async {
                    guard activeURL == targetURL else { return }
                    loadedImage = thumb
                    pdfPageCount = pages
                }
            }
            return
        }

        if item.isTextPreviewable {
            let targetURL = item.url
            DispatchQueue.global(qos: .userInitiated).async {
                guard let handle = try? FileHandle(forReadingFrom: targetURL) else { return }
                defer { try? handle.close() }
                let maxBytes = 6000
                var data = (try? handle.read(upToCount: maxBytes)) ?? Data()
                let truncated = data.count == maxBytes
                // Avoid splitting a multi-byte UTF-8 sequence at the buffer boundary
                if truncated {
                    while let last = data.last, (last & 0b1100_0000) == 0b1000_0000 {
                        data.removeLast()
                    }
                    if let last = data.last, (last & 0b1100_0000) == 0b1100_0000 {
                        data.removeLast()
                    }
                }
                var text = String(decoding: data, as: UTF8.self)
                if truncated {
                    text += "\n…"
                }
                DispatchQueue.main.async {
                    guard activeURL == targetURL else { return }
                    textSnippet = text
                }
            }
            return
        }

        if item.isDirectory {
            let targetURL = item.url
            DispatchQueue.global(qos: .userInitiated).async {
                let count = (try? FileManager.default.contentsOfDirectory(atPath: targetURL.path).count) ?? 0
                DispatchQueue.main.async {
                    guard activeURL == targetURL else { return }
                    folderChildCount = count
                }
            }
        }
    }
}

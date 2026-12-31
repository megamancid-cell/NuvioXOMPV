import SwiftUI
import UIKit
import CoreImage

final class ImageCacheService: @unchecked Sendable {
    static let shared = ImageCacheService()

    private let cache: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.countLimit = 450
        c.totalCostLimit = 140 * 1024 * 1024
        return c
    }()

    private let focalCache: NSCache<NSURL, NSNumber> = {
        let c = NSCache<NSURL, NSNumber>()
        c.countLimit = 200
        return c
    }()

    func smartFocalX(for url: URL) async -> (focalX: CGFloat, aspectRatio: CGFloat)? {
        guard let img = await loadImage(from: url) else { return nil }
        let w = img.size.width * img.scale
        let h = img.size.height * img.scale
        guard w > 0, h > 0 else { return nil }
        let aspect = w / h
        if let hit = focalCache.object(forKey: url as NSURL) {
            return (CGFloat(hit.doubleValue), aspect)
        }
        guard aspect > 1.15, let cg = img.cgImage else {
            return (0.5, aspect)
        }
        let fx: CGFloat = await Task.detached(priority: .utility) {
            let ci = CIImage(cgImage: cg)
            let detector = CIDetector(
                ofType: CIDetectorTypeFace,
                context: nil,
                options: [CIDetectorAccuracy: CIDetectorAccuracyLow]
            )
            let features = detector?.features(in: ci) ?? []
            guard !features.isEmpty else { return 0.5 }
            let sumX = features.reduce(CGFloat(0)) { $0 + $1.bounds.midX }
            let avgX = sumX / CGFloat(features.count)
            return min(max(avgX / CGFloat(cg.width), 0.15), 0.85)
        }.value
        focalCache.setObject(NSNumber(value: Double(fx)), forKey: url as NSURL)
        return (fx, aspect)
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.urlCache = URLCache(
            memoryCapacity: 60 * 1024 * 1024,
            diskCapacity: 300 * 1024 * 1024,
            diskPath: "NuvioXOImageCache"
        )
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 12
        return URLSession(configuration: cfg)
    }()

    func cachedImage(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func loadImage(from url: URL) async -> UIImage? {
        if let hit = cache.object(forKey: url as NSURL) {
            return hit
        }
        var req = URLRequest(url: url)
        req.cachePolicy = .returnCacheDataElseLoad
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let img = UIImage(data: data) else {
            return nil
        }
        // Pre-decode off the main thread to avoid scroll hitches during CoreAnimation commit.
        let decoded = img.preparingForDisplay() ?? img
        let cost = Int(decoded.size.width * decoded.size.height * decoded.scale * decoded.scale * 4)
        cache.setObject(decoded, forKey: url as NSURL, cost: max(cost, 1))
        return decoded
    }

    func prefetch(urls: [URL]) {
        for url in urls where cache.object(forKey: url as NSURL) == nil {
            Task.detached(priority: .utility) {
                _ = await ImageCacheService.shared.loadImage(from: url)
            }
        }
    }
}

struct SmartHeroImageView<Placeholder: View>: View {
    let url: URL?
    let width: CGFloat
    let height: CGFloat
    let isPortraitHero: Bool
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var focalX: CGFloat = 0.5
    @State private var aspectRatio: CGFloat? = nil

    private var horizontalOffset: CGFloat {
        guard !isPortraitHero, let aspect = aspectRatio, height > 0 else { return 0 }
        let renderedWidth = height * aspect
        let overflow = renderedWidth - width
        guard overflow > 4 else { return 0 }
        return (0.5 - focalX) * overflow
    }

    var body: some View {
        CachedAsyncImage(url: url) { image in
            image
                .resizable()
                .scaledToFill()
                .offset(x: horizontalOffset)
                .frame(width: width, height: height, alignment: isPortraitHero ? .top : .center)
                .clipped()
        } placeholder: {
            placeholder()
        }
        .task(id: url) {
            guard !isPortraitHero, let url else {
                focalX = 0.5
                aspectRatio = nil
                return
            }
            if let result = await ImageCacheService.shared.smartFocalX(for: url) {
                focalX = result.focalX
                aspectRatio = result.aspectRatio
            }
        }
    }
}

struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL?
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?

    init(
        url: URL?,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
        if let url, let hit = ImageCacheService.shared.cachedImage(for: url) {
            _loadedImage = State(initialValue: hit)
        } else {
            _loadedImage = State(initialValue: nil)
        }
    }

    var body: some View {
        Group {
            if let uiImage = loadedImage {
                content(Image(uiImage: uiImage))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                loadedImage = nil
                return
            }
            if let hit = ImageCacheService.shared.cachedImage(for: url) {
                if loadedImage !== hit { loadedImage = hit }
                return
            }
            let img = await ImageCacheService.shared.loadImage(from: url)
            if !Task.isCancelled {
                loadedImage = img
            }
        }
    }
}

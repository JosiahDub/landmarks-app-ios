import SwiftUI
import UIKit

/// Cached image loader that supplies a descriptive User-Agent header so Wikimedia Commons
/// and Yesterdays.today reliably serve images without rate-limiting default URLSession requests.
final class ImageCacheManager: @unchecked Sendable {
    static let shared = ImageCacheManager()

    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        cache.countLimit = 250
        cache.totalCostLimit = 80 * 1024 * 1024 // ~80 MB
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 30 * 1024 * 1024, diskCapacity: 150 * 1024 * 1024)
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0 (https://riversideca.gov; historic landmarks app)"
        ]
        self.session = URLSession(configuration: config)
    }

    func image(for url: URL) async -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let image = UIImage(data: data) else {
                return nil
            }
            cache.setObject(image, forKey: url as NSURL, cost: data.count)
            return image
        } catch {
            return nil
        }
    }
}

struct CachedRemoteImage<Placeholder: View>: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder()
                    .overlay {
                        if isLoading {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
            }
        }
        .task(id: url) {
            loadedImage = nil
            guard let url else {
                isLoading = false
                return
            }
            isLoading = true
            let img = await ImageCacheManager.shared.image(for: url)
            if !Task.isCancelled {
                loadedImage = img
                isLoading = false
            }
        }
    }
}

import Foundation

struct RemoteDatasetSnapshot: Sendable {
    let landmarks: [Landmark]?
    let landmarkObjects: [LandmarkObject]?
    let creators: [CreatorRecord]?
    let historicDistricts: [HistoricDistrictInfo]?
    let fetchedAt: Date
}

private struct RemoteCacheMetadata: Codable, Sendable {
    let bundleVersion: String
    let fetchedAt: Date
    let etags: [String: String]
}

/// Fetches the latest landmarks, landmark objects, creators, and historic districts JSON
/// directly from the GitHub repository's `main` branch so newly added landmarks (#157+)
/// and objects appear in the iOS app automatically without requiring a new App Store build.
///
/// Uses HTTP ETag (`If-None-Match`) for near-zero-bandwidth checks and validates every file
/// via JSON decoding before persisting to the local cache. Falls back seamlessly to bundled
/// JSON when offline.
actor RemoteDatasetSyncService {
    static let shared = RemoteDatasetSyncService()

    private static let rawBaseURL = "https://raw.githubusercontent.com/JosiahDub/landmarks-app-ios/main/RiversideLandmarks/Resources/"
    private static let autoRefreshInterval: TimeInterval = 15 * 60

    private static let landmarksFile = "landmarks.json"
    private static let objectsFile = "landmark_objects.json"
    private static let creatorsFile = "creators.json"
    private static let districtsFile = "historic_districts.json"
    private static let metadataFile = "metadata.json"

    private let session: URLSession
    private let cacheDirectoryURL: URL?
    private let currentBundleVersion: String
    private let bundledDataModifiedDate: Date

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0 (https://github.com/JosiahDub/landmarks-app-ios)"
        ]
        self.session = URLSession(configuration: config)

        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        self.currentBundleVersion = "\(shortVersion)(\(version))"

        if let url = Bundle.main.url(forResource: "landmarks", withExtension: "json"),
           let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let modDate = attrs[.modificationDate] as? Date {
            self.bundledDataModifiedDate = modDate
        } else {
            self.bundledDataModifiedDate = .distantPast
        }

        if let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let dir = caches.appendingPathComponent("remote_dataset_cache", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.cacheDirectoryURL = dir
        } else {
            self.cacheDirectoryURL = nil
        }
    }

    private func isCacheFreshForCurrentBuild(_ meta: RemoteCacheMetadata) -> Bool {
        meta.bundleVersion == currentBundleVersion && meta.fetchedAt >= bundledDataModifiedDate
    }

    func loadCachedDataset() -> RemoteDatasetSnapshot? {
        guard let meta = loadMetadata() else { return nil }
        // Ignore stale cache from an older app build or older Xcode rebuild
        guard isCacheFreshForCurrentBuild(meta) else { return nil }

        let landmarks: [Landmark]? = loadCachedFile(Self.landmarksFile, as: [Landmark].self)
        let objects: [LandmarkObject]? = loadCachedFile(Self.objectsFile, as: [LandmarkObject].self)
        let creators: [CreatorRecord]? = loadCachedFile(Self.creatorsFile, as: [CreatorRecord].self)
        let districts: [HistoricDistrictInfo]? = loadCachedFile(Self.districtsFile, as: [HistoricDistrictInfo].self)

        guard landmarks != nil || objects != nil || creators != nil || districts != nil else {
            return nil
        }

        return RemoteDatasetSnapshot(
            landmarks: landmarks,
            landmarkObjects: objects,
            creators: creators,
            historicDistricts: districts,
            fetchedAt: meta.fetchedAt
        )
    }

    func sync(force: Bool = false) async -> RemoteDatasetSnapshot? {
        let existingMeta = loadMetadata()
        let isSameBuild = existingMeta.map(isCacheFreshForCurrentBuild) ?? false

        if !force, isSameBuild, let lastFetch = existingMeta?.fetchedAt,
           Date().timeIntervalSince(lastFetch) < Self.autoRefreshInterval {
            return loadCachedDataset()
        }

        let previousEtags = isSameBuild ? (existingMeta?.etags ?? [:]) : [:]
        var etags = previousEtags
        var anyNetworkSuccess = false

        async let lmsResult = fetchFile(Self.landmarksFile, etag: previousEtags[Self.landmarksFile], as: [Landmark].self, requireNonEmpty: true)
        async let objsResult = fetchFile(Self.objectsFile, etag: previousEtags[Self.objectsFile], as: [LandmarkObject].self, requireNonEmpty: true)
        async let crsResult = fetchFile(Self.creatorsFile, etag: previousEtags[Self.creatorsFile], as: [CreatorRecord].self, requireNonEmpty: true)
        async let distsResult = fetchFile(Self.districtsFile, etag: previousEtags[Self.districtsFile], as: [HistoricDistrictInfo].self, requireNonEmpty: false)

        let (lms, objs, crs, dists) = await (lmsResult, objsResult, crsResult, distsResult)

        let resolvedLandmarks = resolve(lms, filename: Self.landmarksFile, etags: &etags, anySuccess: &anyNetworkSuccess, fallbackToCache: isSameBuild)
        let resolvedObjects = resolve(objs, filename: Self.objectsFile, etags: &etags, anySuccess: &anyNetworkSuccess, fallbackToCache: isSameBuild)
        let resolvedCreators = resolve(crs, filename: Self.creatorsFile, etags: &etags, anySuccess: &anyNetworkSuccess, fallbackToCache: isSameBuild)
        let resolvedDistricts = resolve(dists, filename: Self.districtsFile, etags: &etags, anySuccess: &anyNetworkSuccess, fallbackToCache: isSameBuild)

        guard anyNetworkSuccess else {
            return isSameBuild ? loadCachedDataset() : nil
        }

        let now = Date()
        saveMetadata(RemoteCacheMetadata(bundleVersion: currentBundleVersion, fetchedAt: now, etags: etags))

        return RemoteDatasetSnapshot(
            landmarks: resolvedLandmarks,
            landmarkObjects: resolvedObjects,
            creators: resolvedCreators,
            historicDistricts: resolvedDistricts,
            fetchedAt: now
        )
    }

    // MARK: - Private Networking & Disk Cache Helpers

    private enum FetchOutcome<T: Sendable>: Sendable {
        case updated(value: T, rawData: Data, etag: String?)
        case notModified
        case failed
    }

    private func fetchFile<T: Decodable & Collection & Sendable>(
        _ filename: String,
        etag: String?,
        as type: T.Type,
        requireNonEmpty: Bool
    ) async -> FetchOutcome<T> {
        guard let url = URL(string: Self.rawBaseURL + filename) else {
            return .failed
        }
        var request = URLRequest(url: url)
        if let etag, !etag.isEmpty {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .failed
            }
            if http.statusCode == 304 {
                return .notModified
            }
            guard (200..<300).contains(http.statusCode), !data.isEmpty else {
                return .failed
            }
            let decoded = try JSONDecoder().decode(T.self, from: data)
            if requireNonEmpty && decoded.isEmpty {
                return .failed
            }
            let newEtag = http.value(forHTTPHeaderField: "ETag")
            return .updated(value: decoded, rawData: data, etag: newEtag)
        } catch {
            return .failed
        }
    }

    private func resolve<T: Decodable & Sendable>(
        _ outcome: FetchOutcome<T>,
        filename: String,
        etags: inout [String: String],
        anySuccess: inout Bool,
        fallbackToCache: Bool
    ) -> T? {
        switch outcome {
        case let .updated(value, rawData, etag):
            anySuccess = true
            saveRawFile(rawData, filename: filename)
            if let etag {
                etags[filename] = etag
            }
            return value
        case .notModified:
            anySuccess = true
            return loadCachedFile(filename, as: T.self)
        case .failed:
            return fallbackToCache ? loadCachedFile(filename, as: T.self) : nil
        }
    }

    private func loadMetadata() -> RemoteCacheMetadata? {
        guard let dir = cacheDirectoryURL else { return nil }
        let url = dir.appendingPathComponent(Self.metadataFile)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RemoteCacheMetadata.self, from: data)
    }

    private func saveMetadata(_ meta: RemoteCacheMetadata) {
        guard let dir = cacheDirectoryURL else { return }
        let url = dir.appendingPathComponent(Self.metadataFile)
        if let data = try? JSONEncoder().encode(meta) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func loadCachedFile<T: Decodable>(_ filename: String, as type: T.Type) -> T? {
        guard let dir = cacheDirectoryURL else { return nil }
        let url = dir.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func saveRawFile(_ data: Data, filename: String) {
        guard let dir = cacheDirectoryURL else { return }
        let url = dir.appendingPathComponent(filename)
        try? data.write(to: url, options: .atomic)
    }
}

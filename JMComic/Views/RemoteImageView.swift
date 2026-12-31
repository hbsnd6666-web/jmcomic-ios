import SwiftUI
import UIKit

final class RemoteImageLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var isLoading = false

    private static let cache = NSCache<NSString, NSData>()
    private var task: Task<Void, Never>?

    deinit { task?.cancel() }

    func load(_ rawURL: String?) {
        task?.cancel()
        image = nil
        isLoading = false
        guard let rawURL = rawURL, !rawURL.isEmpty else { return }

        let key = rawURL as NSString
        if let cached = Self.cache.object(forKey: key) {
            image = UIImage(data: cached as Data)
            return
        }

        isLoading = true
        task = Task { [weak self] in
            for candidate in ApiService.shared.imageURLCandidates(rawURL) {
                if Task.isCancelled { break }
                do {
                    let data = try await HttpClient.shared.downloadBinary(url: candidate)
                    if Task.isCancelled { break }
                    guard let loaded = UIImage(data: data) else { continue }
                    Self.cache.setObject(data as NSData, forKey: key)
                    await MainActor.run {
                        guard let self = self else { return }
                        self.image = loaded
                        self.isLoading = false
                    }
                    return
                } catch {
                    continue
                }
            }
            await MainActor.run {
                self?.isLoading = false
            }
        }
    }
}

struct RemoteImageView: View {
    let url: String?
    var placeholder: AnyView = AnyView(
        Rectangle().fill(Color.secondary.opacity(0.15))
            .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
    )

    @StateObject private var loader = RemoteImageLoader()

    var body: some View {
        Group {
            if let image = loader.image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if loader.isLoading {
                ZStack {
                    Rectangle().fill(Color.secondary.opacity(0.12))
                    ProgressView().tint(.secondary)
                }
            } else {
                placeholder
            }
        }
        .onAppear { loader.load(url) }
        .onChange(of: url) { _, newValue in loader.load(newValue) }
    }
}

struct AlbumCoverView: View {
    let albumId: Int
    let image: String
    var firstPhotoId: String? = nil

    @State private var resolvedURL: String?

    var body: some View {
        RemoteImageView(url: resolvedURL)
            .task(id: albumId) {
                resolvedURL = await ApiService.shared.resolveCover(
                    albumId: albumId, image: image, firstPhotoId: firstPhotoId
                )
            }
    }
}

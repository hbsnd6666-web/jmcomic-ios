import SwiftUI

struct ReaderView: View {
    let route: ChapterRoute

    @State private var images: [JmImageInfo] = []
    @State private var decoded: [String: Data] = [:]
    @State private var scrambleId: Int = SCRAMBLE_220980
    @State private var currentPage = 0
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showingControls = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if isLoading {
                ProgressView().tint(.white)
            } else if let error = errorMessage {
                VStack(spacing: 12) {
                    Text(error).foregroundStyle(.white).font(.caption)
                    Button("重试") { Task { await load() } }
                }
            } else {
                TabView(selection: $currentPage) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, img in
                        ReaderPageView(imageData: decoded[img.imgName], index: index, total: images.count)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .onChange(of: currentPage) { _ in saveProgress() }

                if showingControls {
                    VStack {
                        Spacer()
                        HStack {
                            Button("上一页") { if currentPage > 0 { currentPage -= 1 } }
                            Spacer()
                            Text("\(currentPage + 1) / \(images.count)")
                                .foregroundStyle(.white).font(.caption)
                            Spacer()
                            Button("下一页") { if currentPage < images.count - 1 { currentPage += 1 } }
                        }
                        .padding()
                        .background(Color.black.opacity(0.7))
                    }
                }
            }
        }
        .navigationTitle(route.chapterName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("下载本章") {
                    DownloadService.shared.enqueue(
                        albumId: route.albumId, albumName: route.albumName,
                        chapterName: route.chapterName, photoId: route.photoId,
                        scrambleId: scrambleId
                    )
                }
            }
        }
        .onTapGesture { showingControls.toggle() }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let data = try await ApiService.shared.getChapterPictures(
                photoId: route.photoId, scrambleId: SCRAMBLE_220980
            )
            images = data.pictures.images
            scrambleId = data.pictures.scrambleId
            let progress = Storage.shared.loadProgress()[route.albumId]
            if let p = progress, p.photoId == route.photoId {
                currentPage = min(max(0, p.page), max(0, images.count - 1))
            }
            await preload()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func preload() async {
        for img in images {
            if decoded[img.imgName] != nil { continue }
            if let raw = try? await HttpClient.shared.downloadBinary(url: img.imgUrl, headers: APP_HEADERS_IMAGE) {
                let num = ImageScramble.segmentationNum(
                    scrambleId: scrambleId,
                    photoId: Int(route.photoId) ?? 0,
                    filename: (img.imgName as NSString).deletingPathExtension
                )
                decoded[img.imgName] = ImageScramble.descramble(raw, num: num) ?? raw
            }
        }
    }

    private func saveProgress() {
        Storage.shared.saveProgress(ReadingProgress(
            albumId: route.albumId,
            albumName: route.albumName,
            chapterName: route.chapterName,
            photoId: route.photoId,
            page: currentPage,
            updateTime: Date().timeIntervalSince1970
        ))
    }
}

struct ReaderPageView: View {
    let imageData: Data?
    let index: Int
    let total: Int

    var body: some View {
        Group {
            if let data = imageData, let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().tint(.white)
            }
        }
        .overlay(alignment: .bottom) {
            Text("\(index + 1) / \(total)")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
                .padding(6)
                .background(Color.black.opacity(0.4))
                .cornerRadius(6)
                .padding(.bottom, 12)
        }
    }
}

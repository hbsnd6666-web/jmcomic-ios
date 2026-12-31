import SwiftUI

struct SearchView: View {
    @State private var keyword = ""
    @State private var results: [RespJmAlbumInfo] = []
    @State private var order = "mr"
    @State private var timeRange = "a"
    @State private var page = 1
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let orders = ["mr", "mv", "mp", "tf", "mv_t", "mv_w", "mv_m"]
    private let times = ["a", "t", "w", "m"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                HStack {
                    TextField("搜索漫画名称或 ID", text: $keyword)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { Task { await search(reset: true) } }
                    Button("搜索") { Task { await search(reset: true) } }
                        .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal)

                HStack {
                    Picker("排序", selection: $order) {
                        ForEach(orders, id: \.self) { Text(ORDER_NAME_MAP[$0] ?? $0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    Picker("时间", selection: $timeRange) {
                        ForEach(times, id: \.self) { Text(TIME_NAME_MAP[$0] ?? $0).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
                .padding(.horizontal)

                if let error = errorMessage {
                    Text(error).font(.caption).foregroundStyle(.red).padding(.horizontal)
                }

                ScrollView {
                    if isLoading && results.isEmpty {
                        ProgressView().padding()
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(results) { album in
                                NavigationLink(value: album) {
                                    AlbumCard(album: album)
                                }
                            }
                        }
                        .padding()
                        if !results.isEmpty {
                            Button("加载更多") {
                                page += 1
                                Task { await search(reset: false) }
                            }
                            .padding()
                        }
                    }
                }
            }
            .navigationTitle("搜索")
            .navigationDestination(for: RespJmAlbumInfo.self) { album in
                AlbumDetailView(albumId: album.id, initialTitle: album.name)
            }
        }
    }

    private func search(reset: Bool) async {
        let q = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        if reset { page = 1; results = [] }
        isLoading = true
        errorMessage = nil
        do {
            let result = try await ApiService.shared.search(keyword: q, page: page, order: order, time: timeRange)
            if let data = result.data {
                if reset { results = data.content }
                else { results.append(contentsOf: data.content) }
            } else {
                errorMessage = result.message
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

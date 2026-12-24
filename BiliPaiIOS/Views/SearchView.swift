import SwiftUI

struct SearchView: View {
    @State private var keyword = ""
    @State private var results: [VideoItem] = []
    @State private var errorMessage: String?
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.secondary)
                }
                ForEach(results) { item in
                    NavigationLink(value: item) {
                        HStack(spacing: 12) {
                            AsyncImage(url: item.coverURL) { phase in
                                switch phase {
                                case .success(let image): image.resizable().scaledToFill()
                                default: Color.gray.opacity(0.2)
                                }
                            }
                            .frame(width: 112, height: 70)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.title).font(.subheadline).lineLimit(2)
                                Text("\(item.author) · \(item.playText)播放 · \(item.durationText)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("搜索")
            .navigationDestination(for: VideoItem.self) { item in
                VideoDetailView(item: item)
            }
            .searchable(text: $keyword, prompt: "搜索视频")
            .onSubmit(of: .search) { Task { await runSearch() } }
            .overlay {
                if isSearching { ProgressView() }
                else if results.isEmpty && errorMessage == nil {
                    Text("输入关键词后回车搜索").foregroundStyle(.secondary)
                }
            }
        }
    }

    @MainActor
    private func runSearch() async {
        let query = keyword.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        isSearching = true
        defer { isSearching = false }
        do {
            results = try await APIClient.shared.search(keyword: query)
            errorMessage = results.isEmpty ? "没有找到相关视频" : nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

import SwiftUI

@MainActor
final class FeedViewModel: ObservableObject {
    enum Kind { case recommend, popular }
    @Published var items: [VideoItem] = []
    @Published var errorMessage: String?
    @Published var isLoading = false
    private var page = 1

    func load(kind: Kind, reset: Bool) async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        if reset { page = 1 }
        do {
            let fetched: [VideoItem]
            switch kind {
            case .recommend: fetched = try await APIClient.shared.recommend()
            case .popular: fetched = try await APIClient.shared.popular(page: page)
            }
            if reset {
                items = fetched
            } else {
                let known = Set(items.map(\.bvid))
                items += fetched.filter { !known.contains($0.bvid) }
            }
            page += 1
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct FeedView: View {
    let kind: FeedViewModel.Kind
    @StateObject private var model = FeedViewModel()
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if let error = model.errorMessage, model.items.isEmpty {
                    VStack(spacing: 12) {
                        Text(error).foregroundStyle(.secondary)
                        Button("重试") { Task { await model.load(kind: kind, reset: true) } }
                    }
                    .padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(model.items) { item in
                            NavigationLink(value: item) {
                                VideoCard(item: item)
                            }
                            .buttonStyle(.plain)
                            .onAppear {
                                if item.id == model.items.last?.id, kind == .popular {
                                    Task { await model.load(kind: kind, reset: false) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 90)
                }
            }
            .navigationTitle(kind == .recommend ? "推荐" : "热门")
            .navigationDestination(for: VideoItem.self) { item in
                VideoDetailView(item: item)
            }
            .refreshable { await model.load(kind: kind, reset: true) }
            .overlay {
                if model.isLoading && model.items.isEmpty { ProgressView() }
            }
            .task {
                if model.items.isEmpty { await model.load(kind: kind, reset: true) }
            }
        }
    }
}

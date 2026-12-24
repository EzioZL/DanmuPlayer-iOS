import SwiftUI

/// Capsule-style floating tab bar, echoing BiliPai's iOS-flavoured bottom bar
/// (original implementation, no copied code).
struct RootView: View {
    enum Tab: Int, CaseIterable {
        case recommend, popular, search, mine
        var title: String {
            switch self {
            case .recommend: return "推荐"
            case .popular: return "热门"
            case .search: return "搜索"
            case .mine: return "我的"
            }
        }
        var icon: String {
            switch self {
            case .recommend: return "play.rectangle.fill"
            case .popular: return "flame.fill"
            case .search: return "magnifyingglass"
            case .mine: return "person.crop.circle.fill"
            }
        }
    }

    @State private var tab: Tab = .recommend

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .recommend: FeedView(kind: .recommend)
                case .popular: FeedView(kind: .popular)
                case .search: SearchView()
                case .mine: MineView()
                }
            }
            capsuleBar
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
    }

    private var capsuleBar: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.rawValue) { item in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { tab = item }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.icon)
                        Text(item.title).font(.caption2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(tab == item ? Color.white : Color.primary)
                    .background {
                        if tab == item {
                            Capsule().fill(Color.pink)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}

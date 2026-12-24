import SwiftUI
import AVKit

@MainActor
final class PlayerViewModel: ObservableObject {
    @Published var detail: VideoDetail?
    @Published var danmaku: [DanmakuItem] = []
    @Published var errorMessage: String?
    @Published var qualityText = ""
    @Published var currentTime: Double = 0
    @Published var showDanmaku = true
    private(set) var player: AVPlayer?
    private var timeObserver: Any?

    func load(bvid: String) async {
        do {
            let detail = try await APIClient.shared.detail(bvid: bvid)
            self.detail = detail
            async let playTask = APIClient.shared.playInfo(bvid: bvid, cid: detail.cid)
            async let danmakuTask = APIClient.shared.danmaku(cid: detail.cid)
            let play = try await playTask
            qualityText = play.qualityDescription
            startPlayer(url: play.url)
            danmaku = (try? await danmakuTask) ?? []
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func startPlayer(url: URL) {
        // Bilibili CDN checks Referer/User-Agent, so attach them to the asset.
        let headers = [
            "Referer": APIClient.referer,
            "User-Agent": APIClient.userAgent
        ]
        let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        self.player = player
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.currentTime = time.seconds }
        }
        player.play()
    }

    func teardown() {
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        player?.pause()
        player = nil
    }
}

struct VideoDetailView: View {
    let item: VideoItem
    @StateObject private var model = PlayerViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                playerArea
                if let detail = model.detail {
                    Text(detail.title).font(.headline)
                    Text("\(detail.author) · \(VideoItem.formatCount(detail.playCount))播放 · \(VideoItem.formatCount(detail.likeCount))点赞 · \(VideoItem.formatCount(detail.coinCount))投币 · \(VideoItem.formatCount(detail.favoriteCount))收藏")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !detail.description.isEmpty {
                        Text(detail.description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(item.title).font(.headline)
                }
                if !model.qualityText.isEmpty {
                    Text(model.qualityText).font(.caption2).foregroundStyle(.tertiary)
                }
                if let error = model.errorMessage {
                    Text(error).foregroundStyle(.red)
                    Button("重试") { Task { await model.load(bvid: item.bvid) } }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 90)
        }
        .navigationTitle("视频")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(model.showDanmaku ? "弹幕开" : "弹幕关") {
                    model.showDanmaku.toggle()
                }
                .font(.caption)
            }
        }
        .task { await model.load(bvid: item.bvid) }
        .onDisappear { model.teardown() }
    }

    @ViewBuilder
    private var playerArea: some View {
        ZStack {
            Color.black
            if let player = model.player {
                VideoPlayer(player: player)
                if model.showDanmaku {
                    DanmakuOverlay(items: model.danmaku, currentTime: model.currentTime)
                        .allowsHitTesting(false)
                }
            } else {
                AsyncImage(url: item.coverURL) { phase in
                    switch phase {
                    case .success(let image): image.resizable().scaledToFill()
                    default: Color.gray.opacity(0.3)
                    }
                }
                ProgressView().tint(.white)
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// Simplified scrolling danmaku: each item lives on screen for 6 seconds,
/// lane chosen by hash so it is stable across re-renders.
struct DanmakuOverlay: View {
    let items: [DanmakuItem]
    let currentTime: Double
    private let lifetime: Double = 6
    private let laneCount = 6

    var body: some View {
        GeometryReader { geo in
            let visible = items.filter { currentTime >= $0.time && currentTime < $0.time + lifetime }
            ForEach(visible) { danmaku in
                let progress = (currentTime - danmaku.time) / lifetime
                let lane = abs(danmaku.text.hashValue) % laneCount
                Text(danmaku.text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(color(from: danmaku.colorHex))
                    .shadow(color: .black.opacity(0.7), radius: 1, x: 0, y: 1)
                    .lineLimit(1)
                    .fixedSize()
                    .position(
                        x: geo.size.width * (1.05 - progress * 1.25),
                        y: 18 + CGFloat(lane) * 22
                    )
            }
        }
        .clipped()
    }

    private func color(from hex: Int) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

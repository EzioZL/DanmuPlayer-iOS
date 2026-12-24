import Foundation

struct APIEnvelope<T: Decodable>: Decodable {
    let code: Int
    let message: String?
    let data: T?
}

struct VideoItem: Identifiable, Hashable {
    var id: String { bvid }
    let bvid: String
    let title: String
    let cover: String
    let author: String
    let playCount: Int
    let danmakuCount: Int
    let durationText: String
    let description: String

    var coverURL: URL? { URL(string: cover.hasPrefix("//") ? "https:" + cover : cover) }
    var playText: String { Self.formatCount(playCount) }
    var danmakuText: String { Self.formatCount(danmakuCount) }

    static func formatCount(_ value: Int) -> String {
        if value >= 100_000_000 { return String(format: "%.1f亿", Double(value) / 100_000_000) }
        if value >= 10_000 { return String(format: "%.1f万", Double(value) / 10_000) }
        return "\(value)"
    }
}

struct VideoDetail: Identifiable {
    var id: String { bvid }
    let bvid: String
    let cid: Int
    let title: String
    let cover: String
    let author: String
    let description: String
    let playCount: Int
    let likeCount: Int
    let coinCount: Int
    let favoriteCount: Int
    var coverURL: URL? { URL(string: cover.hasPrefix("//") ? "https:" + cover : cover) }
}

struct DanmakuItem: Identifiable {
    let id = UUID()
    let time: Double
    let text: String
    let colorHex: Int
    let mode: Int
}

struct PlayInfo {
    let url: URL
    let qualityDescription: String
}

// MARK: - Raw payloads (fields optional: Bilibili payloads vary by endpoint)

struct PopularData: Decodable {
    let list: [PopularVideo]?
}
struct PopularVideo: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let desc: String?
    let duration: Int?
    let owner: Owner?
    let stat: Stat?
    struct Owner: Decodable { let name: String? }
    struct Stat: Decodable { let view: Int?; let danmaku: Int? }
    func toItem() -> VideoItem? {
        guard let bvid, let title else { return nil }
        return VideoItem(bvid: bvid, title: title, cover: pic ?? "",
                         author: owner?.name ?? "未知UP主",
                         playCount: stat?.view ?? 0, danmakuCount: stat?.danmaku ?? 0,
                         durationText: Format.duration(duration ?? 0), description: desc ?? "")
    }
}

struct RecommendData: Decodable {
    let item: [RecommendVideo]?
}
struct RecommendVideo: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let duration: Int?
    let owner: PopularVideo.Owner?
    let stat: PopularVideo.Stat?
    func toItem() -> VideoItem? {
        guard let bvid, let title else { return nil }
        return VideoItem(bvid: bvid, title: title, cover: pic ?? "",
                         author: owner?.name ?? "未知UP主",
                         playCount: stat?.view ?? 0, danmakuCount: stat?.danmaku ?? 0,
                         durationText: Format.duration(duration ?? 0), description: "")
    }
}

struct SearchData: Decodable {
    let result: [SearchGroup]?
}
struct SearchGroup: Decodable {
    let resultType: String?
    let data: [SearchVideo]?
    enum CodingKeys: String, CodingKey { case resultType = "result_type"; case data }
}
struct SearchVideo: Decodable {
    let bvid: String?
    let title: String?
    let pic: String?
    let author: String?
    let play: Int?
    let videoReview: Int?
    let duration: String?
    let description: String?
    enum CodingKeys: String, CodingKey {
        case bvid, title, pic, author, play, duration, description
        case videoReview = "video_review"
    }
    func toItem() -> VideoItem? {
        guard let bvid, let title else { return nil }
        let clean = title.replacingOccurrences(of: "<em class=\"keyword\">", with: "")
            .replacingOccurrences(of: "</em>", with: "")
        return VideoItem(bvid: bvid, title: clean, cover: pic ?? "",
                         author: author ?? "未知UP主",
                         playCount: play ?? 0, danmakuCount: videoReview ?? 0,
                         durationText: duration ?? "", description: description ?? "")
    }
}

struct ViewData: Decodable {
    let bvid: String?
    let cid: Int?
    let title: String?
    let pic: String?
    let desc: String?
    let owner: PopularVideo.Owner?
    let stat: ViewStat?
    struct ViewStat: Decodable {
        let view: Int?; let like: Int?; let coin: Int?; let favorite: Int?
    }
    func toDetail() -> VideoDetail? {
        guard let bvid, let cid, let title else { return nil }
        return VideoDetail(bvid: bvid, cid: cid, title: title, cover: pic ?? "",
                           author: owner?.name ?? "未知UP主", description: desc ?? "",
                           playCount: stat?.view ?? 0, likeCount: stat?.like ?? 0,
                           coinCount: stat?.coin ?? 0, favoriteCount: stat?.favorite ?? 0)
    }
}

struct PlayURLData: Decodable {
    let quality: Int?
    let durl: [Durl]?
    let dash: Dash?
    struct Durl: Decodable { let url: String?; let backupUrl: [String]?
        enum CodingKeys: String, CodingKey { case url; case backupUrl = "backup_url" } }
    struct Dash: Decodable { let video: [DashStream]?; let audio: [DashStream]? }
    struct DashStream: Decodable { let baseUrl: String?; let backupUrl: [String]?
        enum CodingKeys: String, CodingKey { case baseUrl = "base_url"; case backupUrl = "backup_url" } }
}

struct NavData: Decodable {
    let wbiImg: WbiImg?
    enum CodingKeys: String, CodingKey { case wbiImg = "wbi_img" }
    struct WbiImg: Decodable { let imgUrl: String?; let subUrl: String?
        enum CodingKeys: String, CodingKey { case imgUrl = "img_url"; case subUrl = "sub_url" } }
}

struct QRGenerateData: Decodable {
    let url: String?
    let qrcodeKey: String?
    enum CodingKeys: String, CodingKey { case url; case qrcodeKey = "qrcode_key" }
}
struct QRPollData: Decodable {
    let code: Int?
    let message: String?
    let url: String?
    let refreshToken: String?
    enum CodingKeys: String, CodingKey { case code, message, url; case refreshToken = "refresh_token" }
}

enum Format {
    static func duration(_ seconds: Int) -> String {
        if seconds >= 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60) }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

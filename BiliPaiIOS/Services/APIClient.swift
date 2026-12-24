import Foundation

enum APIError: LocalizedError {
    case badURL
    case http(Int)
    case api(code: Int, message: String)
    case emptyData

    var errorDescription: String? {
        switch self {
        case .badURL: return "请求地址无效"
        case .http(let code): return "网络请求失败（HTTP \(code)）"
        case .api(let code, let message): return "接口返回错误 \(code)：\(message)"
        case .emptyData: return "接口没有返回数据"
        }
    }
}

/// Shared networking. All endpoints work without login for the MVP;
/// when a cookie is stored it is attached automatically.
final class APIClient {
    static let shared = APIClient()
    private init() {}

    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
    static let referer = "https://www.bilibili.com/"

    private var cachedWBIKeys: (img: String, sub: String)?

    private func makeRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(Self.referer, forHTTPHeaderField: "Referer")
        if let cookie = KeychainStore.load(SessionStore.cookieKey), !cookie.isEmpty {
            request.setValue(cookie, forHTTPHeaderField: "Cookie")
        }
        return request
    }

    func get<T: Decodable>(_ type: T.Type, url: URL) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: makeRequest(url: url))
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.http(http.statusCode)
        }
        let envelope = try JSONDecoder().decode(APIEnvelope<T>.self, from: data)
        guard envelope.code == 0 else {
            throw APIError.api(code: envelope.code, message: envelope.message ?? "未知错误")
        }
        guard let payload = envelope.data else { throw APIError.emptyData }
        return payload
    }

    /// Raw request that also returns response headers (needed for QR login cookies).
    func raw(url: URL) async throws -> (Data, HTTPURLResponse?) {
        let (data, response) = try await URLSession.shared.data(for: makeRequest(url: url))
        return (data, response as? HTTPURLResponse)
    }

    private func url(_ base: String, _ items: [URLQueryItem]) throws -> URL {
        var components = URLComponents(string: base)
        components?.queryItems = items
        guard let url = components?.url else { throw APIError.badURL }
        return url
    }

    // MARK: - Feeds

    func popular(page: Int = 1) async throws -> [VideoItem] {
        let endpoint = try url("https://api.bilibili.com/x/web-interface/popular", [
            URLQueryItem(name: "pn", value: "\(page)"),
            URLQueryItem(name: "ps", value: "20")
        ])
        let data = try await get(PopularData.self, url: endpoint)
        return (data.list ?? []).compactMap { $0.toItem() }
    }

    /// Recommendation feed needs WBI signing; falls back to popular on any failure
    /// so the home tab always shows something without login.
    func recommend() async throws -> [VideoItem] {
        do {
            let keys = try await wbiKeys()
            let params: [String: String] = [
                "fresh_type": "3",
                "version": "1",
                "ps": "20",
                "fresh_idx": "1",
                "fresh_idx_1h": "1",
                "fetch_row": "1"
            ]
            let items = WBISigner.sign(params: params, imgKey: keys.img, subKey: keys.sub)
            let endpoint = try url("https://api.bilibili.com/x/web-interface/wbi/index/top/feed/rcmd", items)
            let data = try await get(RecommendData.self, url: endpoint)
            let videos = (data.item ?? []).compactMap { $0.toItem() }
            if videos.isEmpty { throw APIError.emptyData }
            return videos
        } catch {
            return try await popular()
        }
    }

    private func wbiKeys() async throws -> (img: String, sub: String) {
        if let cachedWBIKeys { return cachedWBIKeys }
        // nav returns code -101 when logged out but still carries wbi_img,
        // so decode the envelope manually instead of using get().
        let endpoint = try url("https://api.bilibili.com/x/web-interface/nav", [])
        let (data, _) = try await raw(url: endpoint)
        let envelope = try JSONDecoder().decode(APIEnvelope<NavData>.self, from: data)
        guard let imgUrl = envelope.data?.wbiImg?.imgUrl,
              let subUrl = envelope.data?.wbiImg?.subUrl else {
            throw APIError.emptyData
        }
        let keys = (img: WBISigner.key(from: imgUrl), sub: WBISigner.key(from: subUrl))
        cachedWBIKeys = keys
        return keys
    }

    // MARK: - Search / detail / playback

    func search(keyword: String, page: Int = 1) async throws -> [VideoItem] {
        let endpoint = try url("https://api.bilibili.com/x/web-interface/search/all/v2", [
            URLQueryItem(name: "keyword", value: keyword),
            URLQueryItem(name: "page", value: "\(page)")
        ])
        let data = try await get(SearchData.self, url: endpoint)
        let group = (data.result ?? []).first { $0.resultType == "video" }
        return (group?.data ?? []).compactMap { $0.toItem() }
    }

    func detail(bvid: String) async throws -> VideoDetail {
        let endpoint = try url("https://api.bilibili.com/x/web-interface/view", [
            URLQueryItem(name: "bvid", value: bvid)
        ])
        let data = try await get(ViewData.self, url: endpoint)
        guard let detail = data.toDetail() else { throw APIError.emptyData }
        return detail
    }

    /// fnval=1 asks for the progressive (durl) MP4 stream that AVPlayer can play
    /// directly. DASH (fnval=16+) splits audio/video and needs a custom
    /// AVAssetResourceLoader or an mpv/VLC core, which is out of MVP scope;
    /// quality is therefore capped (typically 480P/720P, login may raise it).
    func playInfo(bvid: String, cid: Int) async throws -> PlayInfo {
        let endpoint = try url("https://api.bilibili.com/x/player/playurl", [
            URLQueryItem(name: "bvid", value: bvid),
            URLQueryItem(name: "cid", value: "\(cid)"),
            URLQueryItem(name: "qn", value: "64"),
            URLQueryItem(name: "fnval", value: "1"),
            URLQueryItem(name: "fourk", value: "0")
        ])
        let data = try await get(PlayURLData.self, url: endpoint)
        if let raw = data.durl?.first?.url, let streamURL = URL(string: raw) {
            return PlayInfo(url: streamURL, qualityDescription: "渐进式 MP4（清晰度 \(data.quality ?? 0)）")
        }
        // Fallback: DASH video-only stream (no audio) so something plays.
        if let raw = data.dash?.video?.first?.baseUrl, let streamURL = URL(string: raw) {
            return PlayInfo(url: streamURL, qualityDescription: "DASH 视频流（无音频，MVP 限制）")
        }
        throw APIError.emptyData
    }

    func danmaku(cid: Int) async throws -> [DanmakuItem] {
        guard let endpoint = URL(string: "https://api.bilibili.com/x/v1/dm/list.so?oid=\(cid)") else {
            throw APIError.badURL
        }
        let (data, _) = try await raw(url: endpoint)
        return DanmakuParser.parse(data)
    }

    // MARK: - QR login

    func qrGenerate() async throws -> (loginURL: String, key: String) {
        let endpoint = try url("https://passport.bilibili.com/x/passport-login/web/qrcode/generate", [])
        let data = try await get(QRGenerateData.self, url: endpoint)
        guard let loginURL = data.url, let key = data.qrcodeKey else { throw APIError.emptyData }
        return (loginURL, key)
    }

    /// Poll result codes: 0 success, 86038 QR expired, 86090 scanned awaiting
    /// confirmation, 86101 not scanned yet.
    func qrPoll(key: String) async throws -> (code: Int, cookie: String?) {
        let endpoint = try url("https://passport.bilibili.com/x/passport-login/web/qrcode/poll", [
            URLQueryItem(name: "qrcode_key", value: key)
        ])
        let (data, response) = try await raw(url: endpoint)
        let envelope = try JSONDecoder().decode(APIEnvelope<QRPollData>.self, from: data)
        let code = envelope.data?.code ?? envelope.code
        var cookie: String?
        if code == 0, let headers = response?.allHeaderFields as? [String: String],
           let url = response?.url {
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
            let pairs = cookies.map { "\($0.name)=\($0.value)" }
            if !pairs.isEmpty { cookie = pairs.joined(separator: "; ") }
        }
        return (code, cookie)
    }
}

import Foundation
import CryptoKit

/// Bilibili WBI request signing (used by the recommendation feed).
/// Algorithm: take img_key + sub_key, permute with the fixed table below,
/// truncate to 32 chars -> mixin key; sort params, append wts,
/// w_rid = md5(query + mixin key).
enum WBISigner {
    private static let mixinKeyEncTab: [Int] = [
        46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
        27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13,
        37, 48, 7, 16, 24, 55, 40, 61, 26, 17, 0, 1, 60, 51, 30, 4,
        22, 25, 54, 21, 56, 59, 6, 63, 57, 62, 11, 36, 20, 34, 44, 52
    ]

    static func mixinKey(imgKey: String, subKey: String) -> String {
        let raw = Array(imgKey + subKey)
        var result = ""
        for index in mixinKeyEncTab where index < raw.count {
            result.append(raw[index])
            if result.count == 32 { break }
        }
        return result
    }

    static func key(from urlString: String) -> String {
        // e.g. https://i0.hdslb.com/bfs/wbi/<key>.png
        let last = urlString.split(separator: "/").last.map(String.init) ?? ""
        return last.split(separator: ".").first.map(String.init) ?? ""
    }

    /// Returns signed query items including wts and w_rid.
    static func sign(params: [String: String], imgKey: String, subKey: String) -> [URLQueryItem] {
        var all = params
        all["wts"] = String(Int(Date().timeIntervalSince1970))
        let filtered = all.mapValues { value in
            value.filter { !"!'()*".contains($0) }
        }
        let query = filtered.keys.sorted().map { key in
            "\(key)=\(filtered[key] ?? "")"
        }.joined(separator: "&")
        let rid = md5(query + mixinKey(imgKey: imgKey, subKey: subKey))
        var items = filtered.keys.sorted().map { URLQueryItem(name: $0, value: filtered[$0]) }
        items.append(URLQueryItem(name: "w_rid", value: rid))
        return items
    }

    static func md5(_ string: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

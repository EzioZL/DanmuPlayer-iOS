import Foundation

/// Parses https://api.bilibili.com/x/v1/dm/list.so XML:
/// <d p="time,mode,size,color,timestamp,pool,uid,rowid">text</d>
final class DanmakuParser: NSObject, XMLParserDelegate {
    private var items: [DanmakuItem] = []
    private var currentAttributes: [String: String] = [:]
    private var currentText = ""
    private var inDanmaku = false

    static func parse(_ data: Data) -> [DanmakuItem] {
        let delegate = DanmakuParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items.sorted { $0.time < $1.time }
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        if elementName == "d" {
            inDanmaku = true
            currentAttributes = attributeDict
            currentText = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inDanmaku { currentText += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        guard elementName == "d", inDanmaku else { return }
        inDanmaku = false
        let parts = (currentAttributes["p"] ?? "").split(separator: ",")
        guard parts.count >= 4, let time = Double(parts[0]) else { return }
        let mode = Int(parts[1]) ?? 1
        let color = Int(parts[3]) ?? 16_777_215
        let text = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        items.append(DanmakuItem(time: time, text: text, colorHex: color, mode: mode))
    }
}

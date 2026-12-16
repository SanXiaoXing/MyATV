import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

final class BoxXML: NSObject, XMLParserDelegate {
    private var classes: [BoxJSON] = []
    private var videos: [BoxJSON] = []
    private var video: BoxJSON?
    private var lines: [String] = []
    private var sources: [String] = []
    private var text = ""
    private var identifier = ""
    private var pages = "1"
    private var recognized = false

    static func parse(_ data: Data) throws -> BoxJSON {
        let bytes = String(decoding: data, as: UTF8.self)
        guard !bytes.localizedCaseInsensitiveContains("<!DOCTYPE"),
              !bytes.localizedCaseInsensitiveContains("<!ENTITY") else {
            throw VODError.message("不支持带文档类型或实体声明的 XML。")
        }
        let reader = BoxXML()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = reader
        guard parser.parse(), reader.recognized else { throw VODError.message("无法读取 CMS XML。") }
        return ["class": reader.classes, "list": reader.videos, "pagecount": reader.pages]
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes attrs: [String: String] = [:]) {
        text = ""
        switch name {
        case "list": recognized = true; pages = attrs["pagecount"] ?? "1"
        case "class": recognized = true
        case "ty": identifier = attrs["id"] ?? ""
        case "video": video = [:]; lines = []; sources = []
        case "dd": sources.append(attrs["flag"] ?? "")
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "ty": classes.append(["type_id": identifier, "type_name": value])
        case "dd": lines.append(value)
        case "video":
            video?["vod_play_from"] = sources.joined(separator: "$$$")
            video?["vod_play_url"] = lines.joined(separator: "$$$")
            if let video { videos.append(video) }
            video = nil
        default:
            let keys = ["id": "vod_id", "name": "vod_name", "pic": "vod_pic", "des": "vod_content",
                        "note": "vod_remarks", "type": "type_name"]
            if let key = keys[name] { video?[key] = value }
        }
        text = ""
    }
}

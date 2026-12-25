import CoreGraphics
import Foundation

struct Screen: Codable, Equatable {
    let id: String
    let area: CGRect
}
struct Window: Codable {
    let app, title, screen: String
    var document: String? = nil
    let frame: CGRect

    func target(_ screens: [Screen]) -> CGRect? {
        guard let s = screens.first(where: { $0.id == screen }) else { return nil }
        let a = s.area
        let original = frame.offsetBy(dx:a.minX,dy:a.minY)
        let visible = screens.map { $0.area.intersection(original) }.filter { !$0.isEmpty }
        if visible.count > 1, visible.contains(where: { $0.minY == original.minY && $0.width >= min(64,original.width) }),
           visible.map({$0.minX}).min() == original.minX, visible.map({$0.maxX}).max() == original.maxX,
           visible.map({$0.maxY}).max() == original.maxY { return original }
        let w = min(a.width, frame.width), h = min(a.height, frame.height)
        return CGRect(x: a.minX + max(0,min(a.width-w,frame.minX)),
                      y: a.minY + max(0,min(a.height-h,frame.minY)),width:w,height:h)
    }
}
struct Layout: Codable {
    let name, setup: String
    let windows: [Window]
}
func setupKey(_ screens: [Screen]) -> String {
    screens.map(\.id).sorted().joined(separator: "+")
}
func match(_ saved: [Window], _ live: [Window]) -> [(Window,Int)] {
    func same(_ a: Window, _ b: Window) -> Bool {
        guard a.app == b.app else { return false }
        if let doc = a.document, !doc.isEmpty { return doc == b.document }
        return !a.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && a.title == b.title
    }
    return saved.compactMap { w in
        let matches = live.indices.filter { same(w,live[$0]) }
        guard matches.count == 1, let j = matches.first,
              saved.filter({same($0,live[j])}).count == 1 else { return nil }
        return (w,j)
    }
}

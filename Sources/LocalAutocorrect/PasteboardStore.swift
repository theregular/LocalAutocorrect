import AppKit
import Foundation

/// Snapshot of every pasteboard item so polish can restore the user's clipboard.
struct PasteboardSnapshot {
    var items: [[NSPasteboard.PasteboardType: Data]]
}

enum PasteboardStore {
    static func snapshot(_ pasteboard: NSPasteboard = .general) -> PasteboardSnapshot {
        let items = (pasteboard.pasteboardItems ?? []).map { item -> [NSPasteboard.PasteboardType: Data] in
            var payload: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    payload[type] = data
                }
            }
            return payload
        }
        return PasteboardSnapshot(items: items)
    }

    static func restore(_ snapshot: PasteboardSnapshot, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        let restored: [NSPasteboardItem] = snapshot.items.map { payload in
            let item = NSPasteboardItem()
            for (type, data) in payload {
                item.setData(data, forType: type)
            }
            return item
        }
        if !restored.isEmpty {
            pasteboard.writeObjects(restored)
        }
    }

    static func replaceString(_ string: String, on pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    static func string(from pasteboard: NSPasteboard = .general) -> String? {
        pasteboard.string(forType: .string)
    }
}

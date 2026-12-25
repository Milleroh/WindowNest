import Cocoa
import ApplicationServices

enum WindowAccess {
    static func options(for id: String, prompt: Bool = false) -> [String:Any] {
        var options: [String:Any] = [:]
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = id
        }
        if prompt {
            options[kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String] = true
        }
        return options
    }

    static func allowed(_ id: String) -> Bool {
        guard !id.isEmpty else { return false }
        return AXIsProcessTrustedWithOptions(options(for:id) as CFDictionary)
    }

    static func running() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != getpid() &&
            !($0.bundleIdentifier ?? "").isEmpty
        }
    }

    static func targets(_ ids: Set<String>?, check: (String) -> Bool = allowed) -> Set<String> {
        let candidates = ids ?? Set(running().compactMap(\.bundleIdentifier))
        return candidates.filter { !$0.isEmpty && check($0) }
    }

    @available(macOS 27.3, *)
    static func request(_ id: String) {
        guard !id.isEmpty, !allowed(id) else { return }
        _ = AXIsProcessTrustedWithOptions(options(for:id,prompt:true) as CFDictionary)
    }
}

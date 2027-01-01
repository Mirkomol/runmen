import AppKit

/// Uses the running app the way an impatient person does, in a random but
/// repeatable order. AppKit ends the app if the window cannot take it.
/// Built only by click-test.sh. Arguments: -steps, -seed, -kinds, -log.
@MainActor func clickTest() {
    let options = UserDefaults.standard
    let log = options.string(forKey: "log")!, kinds = options.string(forKey: "kinds")!.split(separator: ",").map(String.init)
    var random = Repeatable(state: UInt64(options.integer(forKey: "seed")))
    FileManager.default.createFile(atPath: log, contents: nil)
    let out = FileHandle(forWritingAtPath: log)!
    func note(_ line: String) { try? out.write(contentsOf: Data((line + "\n").utf8)) }
    var window: NSWindow? { NSApp.windows.first { $0.isMainWindowOfApp } }
    var search: [NSSearchToolbarItem] { window?.toolbar?.items.compactMap { $0 as? NSSearchToolbarItem } ?? [] }

    NSApp.setActivationPolicy(.accessory) // stays out of the way of whoever runs the test
    Task { @MainActor in
        while window == nil { try? await Task.sleep(for: .milliseconds(20)) }
        window?.alphaValue = 0
        window?.ignoresMouseEvents = true
        try? await Task.sleep(for: .seconds(1.5))
        for step in 0..<options.integer(forKey: "steps") {
            let kind = kinds.randomElement(using: &random)!
            var value = ""
            switch kind {
            case "page":
                value = Page.allCases.randomElement(using: &random)!.rawValue
                options.set(value, forKey: "page")
            case "inspector":
                options.set(!options.bool(forKey: "inspector"), forKey: "inspector")
            case "language":
                Words.shared.language = Words.shared.language == .uz ? .en : .uz
            case "size":
                window?.setContentSize(NSSize(width: Int.random(in: 760...1500, using: &random), height: Int.random(in: 480...900, using: &random)))
            case "search":
                value = ["node", "", "3000", "no such thing"].randomElement(using: &random)!
                guard let item = search.first else { break }
                item.beginSearchInteraction()
                item.searchField.stringValue = value
                NotificationCenter.default.post(name: NSControl.textDidChangeNotification, object: item.searchField)
            default: fatalError("unknown kind \(kind)")
            }
            note("\(step) \(kind) \(value)")
            try? await Task.sleep(for: .milliseconds([0, 5, 20, 60, 150, 300].randomElement(using: &random)!))
        }
        try? await Task.sleep(for: .seconds(1))
        note("DONE, search fields: \(search.count)")
        exit(search.count == 1 ? 0 : 1)
    }
}

private struct Repeatable: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 { // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

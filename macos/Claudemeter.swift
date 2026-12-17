// The macOS menu-bar meter. The numbers and the text come from meter.js, the
// same code as the GNOME meter, run in JavaScriptCore; the copy and the fetching
// come from the claudemeter script. The app carries its own copy of both files.

import AppKit
import JavaScriptCore
import ServiceManagement

let home = FileManager.default.homeDirectoryForCurrentUser.path
let env = ProcessInfo.processInfo.environment
let script = Bundle.main.url(forResource: "claudemeter", withExtension: nil)!
let cacheDir = env["XDG_CACHE_HOME"] ?? "\(home)/.cache"
let configFile = "\(env["XDG_CONFIG_HOME"] ?? "\(home)/.config")/claudemeter/config"
let width: CGFloat = 250, inset: CGFloat = 14

func color(_ level: String) -> NSColor {
    switch level {
    case "ok": return .systemGreen
    case "warn": return .systemOrange
    case "high": return .systemRed
    default: return .secondaryLabelColor
    }
}

func text(_ s: String, _ c: NSColor, right: Bool = false) -> NSTextField {
    let f = NSTextField(labelWithString: s)
    f.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    f.textColor = c
    f.alignment = right ? .right : .left
    return f
}

// https://developer.apple.com/documentation/servicemanagement/smappservice
var opensAtLogin: Bool { SMAppService.mainApp.status == .enabled }

func setLogin(_ on: Bool) -> Bool {
    if on != opensAtLogin {
        do { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() } catch { return false }
    }
    return on == opensAtLogin
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let js = JSContext()!
    var values: [NSTextField] = []
    var choices: [(Int, NSMenuItem)] = []
    let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
    let every = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    var used = 0.0, pace: Double? = nil, level = "none"
    var timer: Timer?

    func applicationDidFinishLaunching(_ note: Notification) {
        let url = Bundle.main.url(forResource: "meter", withExtension: "js")!
        js.evaluateScript(try! String(contentsOf: url, encoding: .utf8))

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        for name in js.objectForKeyedSubscript("ROWS").toArray() as! [String] {
            let view = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 22))
            let label = text(name, .secondaryLabelColor), value = text("–", .labelColor, right: true)
            label.frame = NSRect(x: inset, y: 3, width: 90, height: 17)
            value.frame = NSRect(x: inset + 90, y: 3, width: width - 2 * inset - 90, height: 17)
            view.addSubview(label)
            view.addSubview(value)
            let row = NSMenuItem()
            row.view = view
            menu.addItem(row)
            values.append(value)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open Claude", action: #selector(openClaude), keyEquivalent: "o").target = self
        menu.addItem(withTitle: "Update now", action: #selector(updateNow), keyEquivalent: "r").target = self
        let sub = NSMenu()
        for n in js.objectForKeyedSubscript("INTERVALS").toArray() as! [Int] {
            let choice = sub.addItem(withTitle: minutes(n), action: #selector(choose(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = n
            choices.append((n, choice))
        }
        every.submenu = sub
        menu.addItem(every)
        menu.addItem(.separator())
        login.target = self
        menu.addItem(login)
        menu.addItem(withTitle: "Quit claudemeter", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        item.button?.imagePosition = .imageLeft

        mark(configured())
        refresh()
        run(["fetch"])
        // fetch asks Anthropic only once the copy is older than the interval.
        timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.run(["fetch"]) }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func menuWillOpen(_ menu: NSMenu) {
        login.state = opensAtLogin ? .on : .off
        mark(configured())
        refresh()
        run(["fetch"])
    }

    // Bring the Claude app to the front, reopening its window as a click on its
    // Dock icon does; claude.ai in the browser if the app is not installed.
    @objc func openClaude() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") else {
            NSWorkspace.shared.open(URL(string: "https://claude.ai")!)
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }

    @objc func toggleLogin() {
        if !setLogin(!opensAtLogin) { SMAppService.openSystemSettingsLoginItems() }
    }

    @objc func updateNow() { run(["fetch", "--force"]) }

    @objc func choose(_ sender: NSMenuItem) {
        mark(sender.tag)
        run(["interval", "\(sender.tag)"])
    }

    func minutes(_ n: Int) -> String {
        js.objectForKeyedSubscript("minutes").call(withArguments: [n]).toString()
    }

    func configured() -> Int {
        let config = try? String(contentsOfFile: configFile, encoding: .utf8)
        return Int(js.objectForKeyedSubscript("interval").call(withArguments: [config ?? ""]).toInt32())
    }

    func mark(_ n: Int) {
        every.title = "Update every \(minutes(n))"
        for (m, choice) in choices { choice.state = m == n ? .on : .off }
    }

    // Run `claudemeter <args>`, then read the copy again.
    func run(_ args: [String]) {
        let p = Process()
        p.executableURL = script
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        p.terminationHandler = { _ in DispatchQueue.main.async { self.refresh() } }
        do { try p.run() } catch { refresh() }
    }

    func refresh() {
        let copy = try? String(contentsOfFile: "\(cacheDir)/\(js.objectForKeyedSubscript("FILE")!)", encoding: .utf8)
        js.exception = nil
        var m = js.objectForKeyedSubscript("read").call(withArguments: [copy ?? "", Date().timeIntervalSince1970])
        if copy == nil || js.exception != nil || m == nil || m!.isUndefined {
            js.exception = nil
            m = js.objectForKeyedSubscript("NONE")
        }
        let meter = m!
        used = meter.forProperty("used").toDouble()
        let p = meter.forProperty("pace")!
        pace = p.isNull ? nil : p.toDouble()
        level = meter.forProperty("level").toString()
        for (value, s) in zip(values, meter.forProperty("values").toArray() as! [String]) { value.stringValue = s }
        values.first?.textColor = color(level)
        show()
    }

    func show() {
        guard let button = item.button else { return }
        let (used, pace, level) = (self.used, self.pace, self.level)
        button.image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            let c = NSPoint(x: rect.midX, y: rect.midY), r = rect.width / 2 - 1.5
            let track = NSBezierPath()
            track.appendArc(withCenter: c, radius: r, startAngle: 0, endAngle: 360)
            track.lineWidth = 2.5
            NSColor.labelColor.withAlphaComponent(0.25).setStroke()
            track.stroke()
            if used > 0 {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: c, radius: r, startAngle: 90,
                              endAngle: 90 - 360 * min(used, 100) / 100, clockwise: true)
                arc.lineWidth = 2.5
                arc.lineCapStyle = .round
                color(level).setStroke()
                arc.stroke()
            }
            if let pace {
                let a = (90 - 360 * pace / 100) * .pi / 180
                NSColor.labelColor.setFill()
                NSBezierPath(ovalIn: NSRect(x: c.x + r * cos(a) - 1.5, y: c.y + r * sin(a) - 1.5,
                                            width: 3, height: 3)).fill()
            }
            return true
        }
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let title = NSMutableAttributedString(string: pace == nil ? " –" : " \(Int(used))%",
                                              attributes: [.font: font])
        if let pace {
            title.append(NSAttributedString(string: " / \(Int(pace))%",
                                            attributes: [.font: font, .foregroundColor: NSColor.secondaryLabelColor]))
        }
        button.attributedTitle = title
    }
}

// install.sh runs `Claudemeter login [on|off]`, as only the app can change its own login item.
let args = CommandLine.arguments.dropFirst()
if args.first == "login" {
    let done = args.count < 2 || setLogin(args.last == "on")
    print(opensAtLogin ? "on" : "off")
    exit(done ? 0 : 1)
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

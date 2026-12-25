import Cocoa
import ApplicationServices

func screens() -> [Screen] {
    let top = NSScreen.screens.first?.frame.maxY ?? 0
    return NSScreen.screens.compactMap { s in
        guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(n.uint32Value)?.takeRetainedValue() else { return nil }
        let f = s.visibleFrame
        return Screen(id: CFUUIDCreateString(nil,uuid) as String, area: CGRect(x:f.minX,y:top-f.maxY,width:f.width,height:f.height))
    }
}
func readAX(_ e: AXUIElement,_ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    AXUIElementCopyAttributeValue(e,key as CFString,&value)
    return value
}
func getFrame(_ e: AXUIElement) -> CGRect? {
    var p = CGPoint.zero, s = CGSize.zero
    guard let x = readAX(e,"AXPosition"), let y = readAX(e,"AXSize"),
          CFGetTypeID(x) == AXValueGetTypeID(), CFGetTypeID(y) == AXValueGetTypeID(),
          AXValueGetValue(x as! AXValue,.cgPoint,&p),
          AXValueGetValue(y as! AXValue,.cgSize,&s) else { return nil }
    return CGRect(origin:p,size:s)
}
func scan(_ displays: [Screen], allowed: Set<String>) -> [(Window,AXUIElement)] {
    var result = [(Window,AXUIElement)]()
    for app in WindowAccess.running() {
        guard let id = app.bundleIdentifier, allowed.contains(id), WindowAccess.allowed(id) else { continue }
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root,0.35)
        guard let list = readAX(root,"AXWindows") as? [AXUIElement] else { continue }
        for e in list {
            AXUIElementSetMessagingTimeout(e,0.35)
            guard readAX(e,"AXSubrole") as? String == "AXStandardWindow",
                  readAX(e,"AXMinimized") as? Bool != true,
                  readAX(e,"AXFullScreen") as? Bool != true,
                  let f = getFrame(e), f.width > 0, f.height > 0 else { continue }
            func overlap(_ d: Screen) -> CGFloat {
                let r = d.area.intersection(f)
                return r.width*r.height
            }
            guard let d = displays.max(by:{overlap($0)<overlap($1)}), overlap(d)>0 else { continue }
            let w = Window(app:id,title:readAX(e,"AXTitle") as? String ?? "",screen:d.id,
                           document:readAX(e,"AXDocument") as? String,
                           frame:f.offsetBy(dx:-d.area.minX,dy:-d.area.minY))
            result.append((w,e))
        }
    }
    return result
}
func move(_ e: AXUIElement,_ f: CGRect) -> Bool {
    var p = f.origin, s = f.size
    let pos = AXValueCreate(.cgPoint,&p)!, size = AXValueCreate(.cgSize,&s)!
    AXUIElementSetAttributeValue(e,"AXPosition" as CFString,pos)
    AXUIElementSetAttributeValue(e,"AXSize" as CFString,size)
    AXUIElementSetAttributeValue(e,"AXPosition" as CFString,pos)
    guard let r = getFrame(e) else { return false }
    return [r.minX-f.minX,r.minY-f.minY,r.width-f.width,r.height-f.height].allSatisfy { abs($0)<3 }
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    let prefs = UserDefaults.standard
    var layouts = [Layout]()
    var message = "先摆好窗口，再保存布局"
    let worker = DispatchQueue(label:"WindowNest.ax",qos:.userInitiated)
    var busy = false
    var revision = 0
    var dialog = false
    var timer: Timer?
    var damaged = false
    func applicationDidFinishLaunching(_ notification: Notification) {
        status.button?.image = NSImage(systemSymbolName:"house.fill",accessibilityDescription:"窗巢")
        status.button?.toolTip = "窗巢 · WindowNest"
        if let data = prefs.data(forKey:"layouts") {
            do { layouts = try JSONDecoder().decode([Layout].self,from:data) }
            catch { damaged = true; message = "布局读取失败，已暂停写入" }
        }

        let m = NSMenu()
        m.delegate = self
        status.menu = m
        NotificationCenter.default.addObserver(self,selector:#selector(changed),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(changed),name:NSWorkspace.didWakeNotification,object:nil)
        if !prefs.bool(forKey:"introduced") {
            prefs.set(true,forKey:"introduced")
            let alert = NSAlert()
            alert.messageText = "窗巢已在菜单栏运行"
            alert.informativeText = "点击菜单栏的小屋图标保存和恢复布局。请在小屋菜单的「窗口权限」中选择要管理的应用。窗口标题和位置仅保存在本机。"
            alert.addButton(withTitle:"知道了")
            NSApp.activate(ignoringOtherApps:true)
            alert.runModal()
        }
    }
    @objc func permission() {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func requestAccess(_ item:NSMenuItem) {
        guard #available(macOS 27.3, *), let id = item.representedObject as? String else { return }
        WindowAccess.request(id)
        message = "在「窗口权限」中查看授权状态"
    }
    func accessMenu() -> NSMenu {
        let sub = NSMenu()
        if #available(macOS 27.3, *) {
            sub.addItem(withTitle:"已勾选的应用可以管理，点击其他应用申请授权",action:nil,keyEquivalent:"")
            var seen = Set<String>()
            for app in WindowAccess.running().sorted(by:{ ($0.localizedName ?? "") < ($1.localizedName ?? "") }) {
                guard let id = app.bundleIdentifier, seen.insert(id).inserted else { continue }
                let ok = WindowAccess.allowed(id)
                let item = sub.addItem(withTitle:app.localizedName ?? id,action:ok ? nil : #selector(requestAccess),keyEquivalent:"")
                item.target = self
                item.representedObject = id
                item.toolTip = id
                item.state = ok ? .on : .off
            }
            sub.addItem(.separator())
        } else {
            sub.addItem(withTitle:AXIsProcessTrusted() ? "已授权" : "尚未授权",action:nil,keyEquivalent:"")
        }
        sub.addItem(withTitle:"打开系统权限设置…",action:#selector(permission),keyEquivalent:"").target = self
        return sub
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title:String,_ action:Selector? = nil,_ index:Int = 0) -> NSMenuItem {
            let item = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            item.target = self
            item.tag = index
            return item
        }
        let ds = screens(), key = setupKey(ds)
        _ = add("窗巢   ·   \(ds.count) 块屏幕")
        _ = add(message)
        add("窗口权限").submenu = accessMenu()
        menu.addItem(.separator())
        _ = add("保存当前布局…",busy || damaged ? nil : #selector(save))
        if prefs.data(forKey:"previousLayouts") != nil {
            _ = add("撤销上次保存或删除",busy || damaged ? nil : #selector(undo))
        }
        add("切换显示器或唤醒后自动恢复",#selector(toggle)).withState(prefs.bool(forKey:"auto"))
        _ = add("自动恢复使用当前屏幕组合最近选用的布局")
        menu.addItem(.separator())
        let indices = layouts.indices.filter { layouts[$0].setup == key }
        if indices.isEmpty { _ = add("当前屏幕组合暂无布局") }
        for i in indices {
            let l = layouts[i]
            add("\(l.name)   ·   \(l.windows.count) 个窗口",busy ? nil : #selector(restore),i).representedObject = l
            menu.items.last?.state = i == indices.first ? .on : .off
        }
        if !layouts.isEmpty && !busy {
            let sub = NSMenu()
            for l in layouts {
                let item = sub.addItem(withTitle:l.name + (l.setup == key ? "" : "（其他屏幕组合）"),action:#selector(remove),keyEquivalent:"")
                item.target = self; item.representedObject = l
            }
            add("删除布局").submenu = sub
        }
        menu.addItem(.separator())
        _ = add("退出窗巢",#selector(quit))
    }
    func persist() {
        if !damaged, let data = try? JSONEncoder().encode(layouts) { prefs.set(data,forKey:"layouts") }
    }
    func backup() {
        if let data = try? JSONEncoder().encode(layouts) { prefs.set(data,forKey:"previousLayouts") }
    }
    @objc func undo() {
        guard !busy, !damaged, let data = prefs.data(forKey:"previousLayouts"),
              let old = try? JSONDecoder().decode([Layout].self,from:data) else { return }
        layouts = old
        persist()
        prefs.removeObject(forKey:"previousLayouts")
        message = "已撤销上次保存或删除"
    }
    @objc func save() {
        guard !busy else { return }
        dialog = true
        defer { dialog = false }
        guard !damaged else { return }
        let allowed = WindowAccess.targets(nil)
        guard !allowed.isEmpty else {
            message = "请先在「窗口权限」中授权应用"
            let note = NSAlert()
            note.messageText = "还没有可管理的应用"
            note.informativeText = "打开要保存的应用，再从小屋菜单的「窗口权限」中授权。原有布局未更改。"
            note.addButton(withTitle:"知道了")
            NSApp.activate(ignoringOtherApps:true)
            note.runModal()
            return
        }
        let alert = NSAlert()
        alert.messageText = "保存当前布局"
        alert.informativeText = "仅保存已授权应用的普通窗口。同名覆盖前会再次确认。"
        let field = NSTextField(string:"布局 \(layouts.count+1)")
        field.frame = NSRect(x:0,y:0,width:260,height:24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle:"保存"); alert.addButton(withTitle:"取消")
        NSApp.activate(ignoringOtherApps:true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let ds = screens(), key = setupKey(ds)
        guard !ds.isEmpty else { return }
        if let old = layouts.first(where:{$0.name == name && $0.setup == key}) {
            guard Set(old.windows.map(\.app)).isSubset(of:allowed) else {
                message = "原布局包含未运行或未授权的应用，请另存新名称"
                return
            }
            let confirm = NSAlert()
            confirm.messageText = "覆盖「\(old.name)」的 \(old.windows.count) 个窗口？"
            confirm.addButton(withTitle:"取消")
            confirm.addButton(withTitle:"覆盖")
            guard confirm.runModal() == .alertSecondButtonReturn else { return }
        }
        guard screens() == ds else { message = "屏幕已变化，请重新保存"; return }
        busy = true
        message = "正在读取窗口…"
        let generation = revision
        worker.async { [self] in
            let windows = scan(ds,allowed:allowed).map{$0.0}
            DispatchQueue.main.async { [self] in
                busy = false
                guard revision == generation, screens() == ds else { message = "屏幕已变化，请重新保存"; return }
                guard !windows.isEmpty else { message = "未找到可保存的普通窗口"; return }
                backup()
                layouts.removeAll{$0.name == name && $0.setup == key}
                layouts.insert(Layout(name:name,setup:key,windows:windows),at:0)
                persist()
                message = "已保存 \(windows.count) 个窗口"
            }
        }
    }
    @objc func restore(_ item:NSMenuItem) {
        if let l = item.representedObject as? Layout { apply(l) }
    }
    func apply(_ l:Layout, automatic:Bool = false) {
        guard !busy, !dialog else { return }
        let allowed = WindowAccess.targets(Set(l.windows.map(\.app)))
        guard !allowed.isEmpty else { message = "请在「窗口权限」中授权布局里的应用"; return }
        let ds = screens()
        guard l.setup == setupKey(ds) else { return }
        let generation = revision
        busy = true
        message = "正在恢复「\(l.name)」…"
        worker.async { [self] in
            let live = scan(ds,allowed:allowed)
            var count = 0
            for (w,j) in match(l.windows,live.map{$0.0}) {
                let e = live[j].1
                guard WindowAccess.allowed(w.app), let f = w.target(ds) else { continue }
                if let doc = w.document, !doc.isEmpty {
                    guard readAX(e,"AXDocument") as? String == doc else { continue }
                } else if readAX(e,"AXTitle") as? String != w.title { continue }
                guard DispatchQueue.main.sync(execute: { self.revision == generation && screens() == ds && (!automatic || self.prefs.bool(forKey:"auto")) }) else { break }
                if move(e,f) { count += 1 }
            }
            let restored = count
            DispatchQueue.main.async { [self] in
                busy = false
                message = "已确认归位 \(restored) / \(l.windows.count) 个窗口"
                if restored > 0, let i = layouts.firstIndex(where:{$0.name == l.name && $0.setup == l.setup}) {
                    layouts.remove(at:i); layouts.insert(l,at:0); persist()
                }
            }
        }
    }
    @objc func changed() {
        revision += 1
        timer?.invalidate()
        guard prefs.bool(forKey:"auto") else { return }
        schedule()
    }
    func schedule() {
        timer = Timer.scheduledTimer(withTimeInterval:2,repeats:false) { [weak self] _ in
            guard let self, self.prefs.bool(forKey:"auto") else { return }
            if self.busy || self.dialog { self.schedule(); return }
            let key = setupKey(screens())
            if !key.isEmpty, let l = self.layouts.first(where:{$0.setup == key}) {
                self.apply(l,automatic:true)
            }
        }
    }
    @objc func toggle() { prefs.set(!prefs.bool(forKey:"auto"),forKey:"auto") }
    @objc func remove(_ item:NSMenuItem) {
        guard !busy, let l = item.representedObject as? Layout else { return }
        dialog = true
        defer { dialog = false }
        let alert = NSAlert()
        alert.messageText = "删除「\(l.name)」？"
        alert.addButton(withTitle:"取消"); alert.addButton(withTitle:"删除")
        if alert.runModal() == .alertSecondButtonReturn, let i = layouts.firstIndex(where:{$0.name == l.name && $0.setup == l.setup}) {
            backup(); layouts.remove(at:i); persist(); message = "已删除布局"
        }
    }
    @objc func quit() { NSApp.terminate(nil) }
}
extension NSMenuItem {
    func withState(_ enabled:Bool) { state = enabled ? .on : .off }
}
let app = NSApplication.shared
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(.accessory)
app.run()

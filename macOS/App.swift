import SwiftUI
import AppKit

@main @MainActor final class ReadSnap: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let control = Control()
    var window: NSWindow!
    var status: NSStatusItem!
    static func main(){
        let app = NSApplication.shared
        let delegate = ReadSnap()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate){app.run()}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.appearance = NSAppearance(named:.aqua)
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:582,height:614),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        control.window = window
        window.title = "ReadSnap"
        window.animationBehavior = .none
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(paper)
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        let host = NSHostingView(rootView:Home(c:control))
        window.contentView = host
        window.contentMinSize = NSSize(width:540,height:584)
        window.setContentSize(NSSize(width:582,height:614))
        window.center()
        setMenu()
        #if PREVIEW
        control.prepare()
        control.show()
        control.text = "नमस्ते भारत। यह आपका अपना स्क्रीन रीडर है।\n\nSelect a paragraph on your screen and listen to it in English or Hindi."
        control.state = .playing
        control.progress = 0.38
        let testPanel = SelectionPanel(contentRect:NSRect(x:140,y:100,width:540,height:440),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        let testView = Marquee(frame:NSRect(x:0,y:0,width:540,height:440))
        testPanel.contentView = testView
        var picked: CGRect?
        testView.finish = { picked = $0 }
        func pointEvent(_ type:NSEvent.EventType,_ x:CGFloat,_ y:CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with:type,location:CGPoint(x:x,y:y),modifierFlags:[],timestamp:0,windowNumber:testPanel.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
        }
        testView.mouseDown(with:pointEvent(.leftMouseDown,420,180))
        testView.mouseUp(with:pointEvent(.leftMouseUp,20,30))
        print("Selected rect",picked as Any)
        precondition(picked?.width == 400 && picked?.height == 150 && picked?.minX == 160 && picked?.minY == (NSScreen.screens.first!.frame.maxY - 280))
        testView.mouseDown(with:pointEvent(.leftMouseDown,40,40))
        testView.mouseUp(with:pointEvent(.leftMouseUp,41,41))
        precondition(picked == nil)
        print("Selection geometry and cancellation passed")
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8) {
            guard let rep = host.bitmapImageRepForCachingDisplay(in:host.bounds) else {exit(1)}
            host.cacheDisplay(in:host.bounds,to:rep)
            try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"work/preview.png"))
            exit(0)
        }
        #else
        control.refreshAccess()
        control.prepare()
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        control.updateIcon = {[weak self] in self?.refresh()}
        control.register()
        refresh()
        if !control.shortcutOK {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.5){if !self.control.shortcutOK {self.control.register()}}
        }
        if CommandLine.arguments.contains("--capture") { DispatchQueue.main.async {self.control.select()} }
        else {control.show()}
        if CommandLine.arguments.contains("--setup-direct") {
            DispatchQueue.main.async { self.control.requestDirectAccess() }
        }
        #endif
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        #if !PREVIEW
        control.refreshAccess()
        #endif
    }
    func refresh(){
        let icon = control.state == .playing ? "waveform" : (control.state == .paused ? "pause.circle" : "text.viewfinder")
        status.button?.image = NSImage(systemSymbolName:icon,accessibilityDescription:"ReadSnap")
        status.button?.toolTip = "ReadSnap"
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {control.show();return true}
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        func add(_ title:String,_ selector:SelectorType,_ enabled:Bool = true) {
            let item = menu.addItem(withTitle:title,action:selector,keyEquivalent:"")
            item.target = self
            item.isEnabled = enabled
        }
        add("Select area" + (control.shortcutOK ? "    "+control.shortcut : ""),#selector(selectArea),!control.busy)
        add("Open reader",#selector(bringForward))
        menu.addItem(.separator())
        add(control.state == .playing ? "Pause" : (control.state == .paused ? "Resume" : "Speak"),#selector(togglePlay),control.hasText && !control.busy)
        add("Stop speech" + (control.stopOK ? "    ⌥⌘S" : ""),#selector(stop),control.state != .stopped)
        add("Copy text",#selector(copyResult),control.hasText)
        menu.addItem(.separator())
        add("Settings…",#selector(settings))
        add("Quit ReadSnap",#selector(quit))
    }
    typealias SelectorType = ObjectiveC.Selector
    func setMenu(){
        let bar = NSMenu()
        func group(_ name:String) -> NSMenu {
            let item = bar.addItem(withTitle:name,action:nil,keyEquivalent:"")
            let menu = NSMenu(title:name)
            item.submenu = menu
            return menu
        }
        let app = group("ReadSnap")
        app.addItem(withTitle:"About ReadSnap",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(withTitle:"Settings…",action:#selector(settings),keyEquivalent:",").target = self
        app.addItem(.separator())
        app.addItem(withTitle:"Hide ReadSnap",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Quit ReadSnap",action:#selector(quit),keyEquivalent:"q").target = self
        let file = group("File")
        file.addItem(withTitle:"Select Area",action:#selector(selectArea),keyEquivalent:"").target = self
        file.addItem(withTitle:"Open Image…",action:#selector(openFile),keyEquivalent:"o").target = self
        file.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit = group("Edit")
        for (name,sel,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        let speech = group("Speech")
        speech.addItem(withTitle:"Speak / Pause",action:#selector(togglePlay),keyEquivalent:"\r").target = self
        speech.addItem(withTitle:"Stop",action:#selector(stop),keyEquivalent:"").target = self
        NSApp.mainMenu = bar
    }
    @objc func bringForward(){control.show()}
    @objc func selectArea(){control.select()}
    @objc func copyResult(){control.copy()}
    @objc func togglePlay(){if !control.busy {control.play()}}
    @objc func stop(){control.speaker.stop()}
    @objc func settings(){control.show(); control.showSettings = true}
    @objc func openFile(){control.show(); control.openImage()}
    var explicitQuit = false
    @objc func quit(){explicitQuit = true; NSApp.terminate(nil)}
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        guard explicitQuit && control.keepShortcut && control.shortcutOK else {return .terminateNow}
        let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ReadSnap Shortcut.app")
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.arguments = [control.shortcut]
        HotKeys.shared.releaseCapture()
        NSWorkspace.shared.openApplication(at:helper,configuration:config){ app,error in
            DispatchQueue.main.async {
                if app == nil {
                    let alert = NSAlert()
                    alert.messageText = "Shortcut helper could not start"
                    alert.informativeText = error?.localizedDescription ?? "Reopen ReadSnap to use the shortcut."
                    alert.runModal()
                }
                sender.reply(toApplicationShouldTerminate:true)
            }
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification:Notification) {control.speaker.stop()}
}

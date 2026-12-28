import AppKit

@main @MainActor final class Shortcut: NSObject, NSApplicationDelegate {
    var item:NSStatusItem!
    var launching = false
    let host = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static func main(){
        let app = NSApplication.shared
        let delegate = Shortcut()
        app.delegate = delegate
        withExtendedLifetime(delegate){app.run()}
    }
    func applicationDidFinishLaunching(_ notification:Notification){
        guard Bundle(url:host)?.bundleIdentifier == "local.bolsnap.reader" else {NSApp.terminate(nil);return}
        let key = CommandLine.arguments.first(where:HotKeys.choices.contains) ?? HotKeys.choices[0]
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(opened(_:)),name:NSWorkspace.didLaunchApplicationNotification,object:nil)
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName:"text.viewfinder",accessibilityDescription:"ReadSnap Shortcut")
        item.button?.toolTip = "ReadSnap Shortcut "+key
        let menu = NSMenu()
        menu.addItem(withTitle:"Select area    "+key,action:#selector(capture),keyEquivalent:"").target = self
        menu.addItem(withTitle:"Open ReadSnap",action:#selector(openReader),keyEquivalent:"").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit Shortcut Helper",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"")
        item.menu = menu
        HotKeys.shared.action = { [weak self] _ in self?.capture() }
        bind(key,10)
    }
    func bind(_ key:String,_ remaining:Int){
        if HotKeys.shared.capture(key){return}
        if remaining > 0 {DispatchQueue.main.asyncAfter(deadline:.now()+0.15){self.bind(key,remaining-1)}}
        else {item.menu?.items.first?.title = "Shortcut in use · Select area"}
    }
    @objc func opened(_ n:Notification) {
        if let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, app.bundleIdentifier == "local.bolsnap.reader" {NSApp.terminate(nil)}
    }
    @objc func capture(){open(true)}
    @objc func openReader(){open(false)}
    func open(_ capture:Bool){
        guard !launching else{return}
        launching = true
        let config = NSWorkspace.OpenConfiguration()
        config.arguments = capture ? ["--capture"] : []
        config.activates = !capture
        NSWorkspace.shared.openApplication(at:host,configuration:config){ app,_ in
            DispatchQueue.main.async {
                if app != nil { NSApp.terminate(nil) }
                else {self.launching = false; NSSound.beep()}
            }
        }
    }
}

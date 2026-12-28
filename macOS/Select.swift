import AppKit
@preconcurrency import ScreenCaptureKit

final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool {true}
    override func cancelOperation(_ sender: Any?) { (contentView as? Marquee)?.finish(nil) }
}

final class Marquee: NSView {
    var finish: (CGRect?) -> Void = {_ in}
    private var origin: CGPoint?
    private var area: CGRect?
    override var acceptsFirstResponder: Bool {true}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {true}
    override func resetCursorRects() {addCursorRect(bounds, cursor: .crosshair)}
    override func keyDown(with event: NSEvent) { if event.keyCode == 53 {finish(nil)} }
    override func rightMouseDown(with event: NSEvent) {finish(nil)}
    override func mouseDown(with event: NSEvent) {
        origin = convert(event.locationInWindow, from: nil)
        area = nil
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let origin else {return}
        let p = convert(event.locationInWindow, from: nil)
        area = CGRect(x: origin.x,y: origin.y,width: p.x-origin.x,height: p.y-origin.y).standardized.intersection(bounds)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        guard let area, area.width >= 5, area.height >= 5, let window else {finish(nil); return}
        let rect = window.convertToScreen(area)
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        finish(CGRect(x: rect.minX,y: top-rect.maxY,width: rect.width,height: rect.height).integral)
    }
    override func draw(_ dirtyRect: NSRect) {
        let shade = NSBezierPath(rect: bounds)
        shade.windingRule = .evenOdd
        if let area {shade.appendRect(area)}
        NSColor.black.withAlphaComponent(0.30).setFill()
        shade.fill()
        if let area {
            NSColor.white.setStroke()
            let line = NSBezierPath(rect: area.insetBy(dx:-1,dy:-1))
            line.lineWidth = 2
            line.stroke()
            NSColor.systemOrange.setStroke()
            NSBezierPath(rect:area.insetBy(dx:-2.5,dy:-2.5)).stroke()
        } else {
            let hint = "Drag to select text     •     Esc to cancel" as NSString
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14, weight:.medium), .foregroundColor:NSColor.white]
            let size = hint.size(withAttributes: attrs)
            let box = NSRect(x:bounds.midX-size.width/2-18,y:bounds.maxY-106,width:size.width+36,height:size.height+22)
            NSColor(calibratedRed:0.13,green:0.12,blue:0.2,alpha:0.95).setFill()
            NSBezierPath(roundedRect:box,xRadius:12,yRadius:12).fill()
            hint.draw(at:CGPoint(x:box.minX+18,y:box.minY+11),withAttributes:attrs)
        }
    }
}

enum CaptureRoute {
    case direct, picker
    static func choose(authorized:Bool, forcePicker:Bool) -> CaptureRoute {
        authorized && !forcePicker ? .direct : .picker
    }
    static func localRect(_ rect:CGRect, display:CGRect) -> CGRect? {
        let cropped = display.intersection(rect)
        guard !cropped.isNull, cropped.width >= 5, cropped.height >= 5 else { return nil }
        return cropped.offsetBy(dx:-display.minX,dy:-display.minY)
    }
}

@MainActor final class Selector: NSObject, SCContentSharingPickerObserver {
    typealias Completion = (Result<CGImage?,Error>) -> Void
    private var panels = [SelectionPanel]()
    private var done: Completion?
    private var picking = false
    private var filter: SCContentFilter?
    private var screenBounds: CGRect?
    private var ownsPicker = false

    func begin(route: CaptureRoute, _ completion: @escaping Completion) {
        guard done == nil else {return}
        done = completion
        if route == .direct {presentMarquee(NSScreen.screens);return}
        let picker = SCContentSharingPicker.shared
        var config = SCContentSharingPickerConfiguration()
        config.allowedPickerModes = [.singleDisplay]
        config.allowsChangingSelectedContent = false
        picker.defaultConfiguration = config
        picker.add(self)
        ownsPicker = true
        picking = true
        picker.isActive = true
        picker.present(using:.display)
    }

    nonisolated func contentSharingPicker(_ picker:SCContentSharingPicker, didUpdateWith filter:SCContentFilter, for stream:SCStream?) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.picking else {return}
            self.picking = false
            guard let display = filter.includedDisplays.first, filter.includedDisplays.count == 1,
                  let screen = NSScreen.screens.first(where:{
                      ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == display.displayID
                  }) else {self.finish(.failure(ReadingError.unavailable));return}
            self.filter = filter
            let top = NSScreen.screens.first?.frame.maxY ?? 0
            self.screenBounds = CGRect(x:screen.frame.minX,y:top-screen.frame.maxY,width:screen.frame.width,height:screen.frame.height)
            self.presentMarquee([screen])
        }
    }

    nonisolated func contentSharingPicker(_ picker:SCContentSharingPicker,didCancelFor stream:SCStream?) {
        DispatchQueue.main.async { [weak self] in
            if self?.picking == true {self?.finish(.success(nil))}
        }
    }
    nonisolated func contentSharingPickerStartDidFailWithError(_ error:Error) {
        DispatchQueue.main.async { [weak self] in
            if self?.picking == true {self?.finish(.failure(error))}
        }
    }
    private func finish(_ result:Result<CGImage?,Error>) {
        let callback = done
        done = nil
        filter = nil
        screenBounds = nil
        picking = false
        if ownsPicker {
            SCContentSharingPicker.shared.remove(self)
            SCContentSharingPicker.shared.isActive = false
            ownsPicker = false
        }
        callback?(result)
    }
    private func presentMarquee(_ screens:[NSScreen]) {
        for screen in screens {

            let panel = SelectionPanel(contentRect: screen.frame, styleMask:[.borderless,.nonactivatingPanel], backing:.buffered, defer:false)
            panel.setFrame(screen.frame,display:false)
            panel.isReleasedWhenClosed = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.animationBehavior = .none
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
            panel.hidesOnDeactivate = false
            let view = Marquee(frame: NSRect(origin:.zero,size:screen.frame.size))
            view.finish = {[weak self] rect in self?.complete(rect)}
            panel.contentView = view
            panels.append(panel)
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(view)
        }
        if panels.isEmpty {complete(nil)}
    }
    private func complete(_ rect:CGRect?) {
        guard done != nil, !panels.isEmpty || rect == nil else {return}
        panels.forEach{$0.orderOut(nil)}
        panels.removeAll()
        guard let rect else {finish(.success(nil));return}
        Task {
            try? await Task.sleep(nanoseconds:22_000_000)
            do {
                let image:CGImage
                if let filter {
                    guard let screenBounds, let local = CaptureRoute.localRect(rect,display:screenBounds) else {
                        finish(.failure(ReadingError.unavailable));return
                    }
                    let config = SCStreamConfiguration()
                    config.showsCursor = false
                    config.capturesAudio = false
                    config.sourceRect = local
                    let scale = max(1,CGFloat(filter.pointPixelScale))
                    config.width = Int((local.width*scale).rounded())
                    config.height = Int((local.height*scale).rounded())
                    image = try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
                } else {
                    image = try await SCScreenshotManager.captureImage(in:rect)
                }
                finish(.success(image))
            } catch {finish(.failure(error))}
        }
    }
}

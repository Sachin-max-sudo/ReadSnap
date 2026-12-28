import SwiftUI
import Carbon.HIToolbox
import UniformTypeIdentifiers
import AVFoundation

@MainActor final class Control: ObservableObject {
    @Published var automaticCopy: Bool = UserDefaults.standard.object(forKey:"copy") as? Bool ?? true { didSet {UserDefaults.standard.set(automaticCopy,forKey:"copy")} }
    @Published var automaticRead: Bool = UserDefaults.standard.object(forKey:"read") as? Bool ?? true { didSet {UserDefaults.standard.set(automaticRead,forKey:"read")} }
    @Published var keepLines: Bool = UserDefaults.standard.object(forKey:"lines") as? Bool ?? true { didSet {UserDefaults.standard.set(keepLines,forKey:"lines")} }
    @Published var showAfter: Bool = UserDefaults.standard.object(forKey:"show") as? Bool ?? false { didSet {UserDefaults.standard.set(showAfter,forKey:"show")} }
    @Published var mode: Recognition = Recognition(rawValue: UserDefaults.standard.string(forKey:"mode") ?? "") ?? .auto { didSet {UserDefaults.standard.set(mode.rawValue,forKey:"mode")} }
    @Published var voice: VoiceChoice = VoiceChoice(rawValue: UserDefaults.standard.string(forKey:"voiceV3") ?? "") ?? .auto { didSet {UserDefaults.standard.set(voice.rawValue,forKey:"voiceV3")} }
    @Published var speed: Double = UserDefaults.standard.object(forKey:"speedV3") as? Double ?? 1.0 { didSet {UserDefaults.standard.set(speed,forKey:"speedV3")} }
    @Published var hindi:NeuralVoice = NeuralVoice(rawValue: UserDefaults.standard.string(forKey:"autoIndian") ?? "") ?? .rohan { didSet {UserDefaults.standard.set(hindi.rawValue,forKey:"autoIndian")} }
    @Published var shortcut: String = UserDefaults.standard.object(forKey:"key") as? String ?? "⇧⌘2" { didSet {UserDefaults.standard.set(shortcut,forKey:"key")} }
    @Published var keepShortcut = UserDefaults.standard.object(forKey:"keepShortcut") as? Bool ?? true { didSet {UserDefaults.standard.set(keepShortcut,forKey:"keepShortcut")} }
    @Published var shortcutOK = true
    @Published var stopOK = true
    @Published var text = "" {
        didSet {
            count = text.split(whereSeparator:{$0.isWhitespace}).count
            hasText = count > 0
        }
    }
    @Published var state = Reader.State.stopped
    @Published var progress = 0.0
    @Published var busy = false
    @Published var notice = ""
    @Published var showSettings = false
    @Published var authorized = false
    @Published var preferPicker = false
    @Published var requested = false
    func refreshAccess(){
        let granted = CGPreflightScreenCaptureAccess()
        if authorized != granted {authorized = granted}
        if granted {requested = false}
    }
    func requestDirectAccess(){
        refreshAccess()
        guard !authorized else {return}
        if requested {
            if let link = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"){
                NSWorkspace.shared.open(link)
            }
            return
        }
        requested = true
        if CGRequestScreenCaptureAccess() {refreshAccess()}
        if !authorized {
            flash("Screen picker ready")
        }
    }
    @Published var warning = ""
    private(set) var hasText = false
    private(set) var count = 0
    let speaker = Reader()
    let selector = Selector()
    weak var window: NSWindow?
    var updateIcon: () -> Void = {}
    private var noticeID = 0
    private var speechLines:String?
    func prepare(){
        Engine.warmUp()
        RomanHindi.warmUp()
        let bank = VoiceBank.shared
        if !voice.available {voice = .auto; warning = "Previous voice unavailable. Using Indian Clear."}
        if voice.neural && voice.macName == nil {
            bank.warm(voice == .auto ? hindi : (NeuralVoice(rawValue:voice.rawValue.lowercased()) ?? .rohan))

        }
    }
    init(){
        speaker.failed = {[weak self] message in self?.warning = message}

        speaker.changed = {[weak self] state, progress in
            guard let self else {return}
            if state == .stopped {self.previewing = false}
            if self.state != state {
                self.state = state
                self.updateIcon()
            }
            self.progress = progress
        }
    }
    func register() {
        HotKeys.shared.action = {[weak self] key in
            if key == 1 {self?.select()} else {self?.speaker.stop()}
        }
        shortcutOK = HotKeys.shared.capture(shortcut)
        stopOK = HotKeys.shared.bind(2,kVK_ANSI_S,cmdKey | optionKey)
    }
    func changeShortcut(_ value:String) {
        shortcut = value
        shortcutOK = HotKeys.shared.capture(value)
    }
    func show() {
        NSApp.activate(ignoringOtherApps:true)
        if window?.isMiniaturized == true {window?.deminiaturize(nil)}
        window?.makeKeyAndOrderFront(nil)
    }
    func flash(_ message:String){
        noticeID += 1
        let id = noticeID
        notice = message
        DispatchQueue.main.asyncAfter(deadline:.now()+2.2) {
            if self.noticeID == id {self.notice = ""}
        }
    }
    func fail(_ message:String){
        busy = false
        show()
        warning = message
    }
    func select() {
        guard !busy else {return}
        showSettings = false
        warning = ""
        refreshAccess()
        let route = CaptureRoute.choose(authorized:authorized,forcePicker:preferPicker)
        speaker.stop()
        busy = true
        let visible = window?.isVisible == true && window?.isMiniaturized == false
        let foreground = visible && NSApp.isActive
        if visible {window?.orderOut(nil)}
        DispatchQueue.main.async {
            self.selector.begin(route:route) { result in
                if foreground {self.show()} else if visible {self.window?.order(.below,relativeTo:0)}
                switch result {
                case .failure(let error):
                    if route == .direct {self.preferPicker = true}
                    self.fail(route == .direct ? "Capture failed. Select again to use the macOS screen picker." : "Screen picker failed. Try Open image or Paste. (\((error as NSError).code))")
                case .success(nil): self.busy = false
                case .success(let image?):
                    self.process {image}
                }
            }
        }
    }
    func process(_ source: @escaping () throws -> CGImage) {
        speaker.stop()
        busy = true
        warning = ""
        let mode = mode, lines = keepLines
        DispatchQueue.global(qos:.userInitiated).async {
            do {
                let result = try Engine.recognize(source(),mode:mode,keepLines:true)
                DispatchQueue.main.async {
                    self.busy = false
                    self.speechLines = lines ? nil : result
                    self.text = lines ? result : result.replacingOccurrences(of:"\n",with:" ")
                    if self.showAfter || (!self.automaticCopy && !self.automaticRead) { self.show() }
                    if self.automaticCopy {self.copy()} else {self.flash("Text captured")}
                    if self.automaticRead {self.play()}
                    self.updateIcon()
                }
            } catch {
                DispatchQueue.main.async {self.fail(error.localizedDescription)}
            }
        }
    }
    func openImage(){
        guard !busy else {return}
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.prompt = "Read image"
        if panel.runModal() == .OK, let url = panel.url {
            process {try Engine.image(from: CGImageSourceCreateWithURL(url as CFURL,nil))}
        }
    }
    func paste(){
        guard !busy else {return}
        let board = NSPasteboard.general
        if let string = board.string(forType:.string), !string.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            edit(string)
            if automaticRead {play()}
        } else if let data = board.data(forType:.png) ?? board.data(forType:.tiff) {
            process {try Engine.image(from: CGImageSourceCreateWithData(data as CFData,nil))}
        } else {fail("Copy text or an image first, then press Paste.")}
    }
    func copy(){
        guard hasText else {return}
        let board = NSPasteboard.general
        board.clearContents()
        if board.setString(text,forType:.string) {flash("Copied")} else {fail("Couldn’t copy text. Try Copy again.")}
    }
    func edit(_ newValue:String) {
        if state != .stopped {speaker.stop()}
        warning = ""
        notice = ""
        speechLines = nil
        text = newValue
    }
    func play() {
        guard hasText else {return}
        if state == .stopped {
            let needsHindi = voice == .hindi
            if needsHindi && AVSpeechSynthesisVoice(language:"hi-IN") == nil {
                fail("Add a Hindi voice in macOS Accessibility settings to hear Hindi.")
                return
            }
            speaker.start(speechLines ?? text,voice:voice,speed:speed,hindi:hindi)
        } else {speaker.toggle()}
    }
    var selectedVoice: VoiceChoice {
        voice == .auto ? (hindi == .priyamvada ? .priyamvada : .rohan) : voice
    }
    func chooseVoice(_ value:VoiceChoice) {
        guard value.available, selectedVoice != value else {return}
        let preview = previewing
        voice = value
        if value == .rohan || value == .priyamvada {
            hindi = value == .rohan ? .rohan : .priyamvada
            VoiceBank.shared.warm(hindi)
        }
        if preview {speaker.stop()} else {restart()}
    }
    private var previewing = false
    func previewVoice(){
        speaker.start("Your meeting starts at ten. Kal subah, please time par aana. धन्यवाद।",voice:voice,speed:speed,hindi:hindi)
        previewing = state != .stopped
    }
    func editPronunciations(){
        showSettings = false
        DispatchQueue.main.async {
            let dialog = NSAlert()
            dialog.messageText = "Personal pronunciations"
            dialog.informativeText = "Enter one spelling and its Hindi pronunciation per line. For example, Pune = पुणे. This changes only what the Indian voices say."
            let box = NSScrollView(frame:NSRect(x:0,y:0,width:334,height:164))
            box.hasVerticalScroller = true
            box.borderType = .bezelBorder
            let editor = NSTextView(frame:box.bounds)
            editor.isRichText = false
            editor.isAutomaticSpellingCorrectionEnabled = false
            editor.isAutomaticTextReplacementEnabled = false
            editor.font = .systemFont(ofSize:15)
            editor.textContainerInset = NSSize(width:7,height:7)
            editor.string = UserDefaults.standard.string(forKey:"pronunciations") ?? ""
            box.documentView = editor
            dialog.accessoryView = box
            dialog.addButton(withTitle:"Save")
            dialog.addButton(withTitle:"Cancel")
            dialog.window.initialFirstResponder = editor
            if dialog.runModal() == .alertFirstButtonReturn {
                UserDefaults.standard.set(editor.string,forKey:"pronunciations")
                self.flash("Pronunciations saved")
                if self.voice.neural && self.voice != .lessac {self.restart()}
            }
        }
    }
    func setRate(_ rate:Double){
        speed = rate
        if !speaker.changeSpeed(rate) {restart()}
    }
    func restart(){
        if state == .playing {speaker.stop(); play()}
        else if state == .paused {speaker.stop()}
    }
}

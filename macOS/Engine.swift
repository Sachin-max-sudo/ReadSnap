import AppKit
import AVFoundation
import Vision
import ImageIO

enum ReadingError: LocalizedError {
    case empty, badImage, missingLanguage, unavailable
    var errorDescription: String? {
        switch self {
        case .empty: return "No text found. Zoom in or select a clearer area."
        case .badImage: return "Couldn’t read the image. Try a PNG or JPEG."
        case .missingLanguage: return "This version of macOS doesn’t support Hindi recognition."
        case .unavailable: return "Screen capture failed. Check Screen Recording access and try again."
        }
    }
}

enum Recognition: String, CaseIterable {
    case auto = "Automatic", en = "English", hi = "Hindi"
}
enum VoiceChoice: String, CaseIterable {
    case auto = "Auto voice", india = "English · India", hindi = "Hindi", us = "English · US", uk = "English · UK"
    case rohan = "Rohan", priyamvada = "Priyamvada", lessac = "Lessac"
    case aman = "Aman", tara = "Tara", rishi = "Rishi", lekha = "Lekha"
    static var maleIndia:[Self] { [Self.aman,.rishi,.rohan].filter{$0.available} }
    static var femaleIndia:[Self] { [Self.tara,.lekha,.priyamvada].filter{$0.available} }
    var macName:String? { [.aman,.tara,.rishi,.lekha].contains(self) ? rawValue : nil }
    var available:Bool { macName.map { LocalSpeech.names.contains($0) } ?? true }
    var neural:Bool {macName != nil || self == .auto || self == .rohan || self == .priyamvada || self == .lessac}
    var label:String {self == .auto ? "Indian · Clear" : rawValue}
    func locale(for text: String) -> String {
        switch self {
        case .auto: return text.unicodeScalars.contains(where: { (0x0900...0x097F).contains($0.value) }) ? "hi-IN" : "en-IN"
        case .india,.aman,.tara,.rishi: return "en-IN"
        case .lekha,.hindi, .rohan, .priyamvada: return "hi-IN"
        case .us, .lessac: return "en-US"
        case .uk: return "en-GB"
        }
    }
}

enum Engine {
    static let hasHindi:Bool = {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        return (try? request.supportedRecognitionLanguages().contains("hi-IN")) ?? false
    }()
    static func warmUp() {
        // Prepare both scripts with synthetic text. No screen or clipboard access.
        DispatchQueue.global(qos:.utility).async {
            guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:600,pixelsHigh:140,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) else {return}
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
            NSColor.white.setFill()
            NSRect(x:0,y:0,width:600,height:140).fill()
            ("Read from screen\nनमस्ते भारत" as NSString).draw(in:NSRect(x:14,y:0,width:570,height:130),withAttributes:[.font:NSFont.systemFont(ofSize:38),.foregroundColor:NSColor.black])
            NSGraphicsContext.restoreGraphicsState()
            if let image = bitmap.cgImage { _ = try? recognize(image,mode:.auto,keepLines:true) }
        }
    }

    static func image(from source: CGImageSource?) throws -> CGImage {
        let options: [CFString:Any] = [
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 6000
        ]
        guard let source, let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {throw ReadingError.badImage}
        return image
    }

    static func recognize(_ image: CGImage, mode: Recognition, keepLines: Bool, preferFast:Bool = true) throws -> String {
        let request = VNRecognizeTextRequest()
        let fast = mode == .en && preferFast
        request.recognitionLevel = fast ? .fast : .accurate
        request.usesLanguageCorrection = !fast
        let hindi = hasHindi
        switch mode {
        case .auto:
            request.automaticallyDetectsLanguage = true
            request.recognitionLanguages = hindi ? ["en-US", "hi-IN"] : ["en-US"]
        case .en: request.recognitionLanguages = ["en-US"]
        case .hi:
            guard hindi else {throw ReadingError.missingLanguage}
            request.recognitionLanguages = ["hi-IN", "en-US"]
        }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        if fast && ((request.results ?? []).isEmpty || (request.results ?? []).contains(where: {($0.topCandidates(1).first?.confidence ?? 0) < 0.55})) {
            return try recognize(image, mode:mode, keepLines:keepLines, preferFast:false)
        }
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines) }.filter{ !$0.isEmpty }
        guard !lines.isEmpty else {throw ReadingError.empty}
        return lines.joined(separator: keepLines ? "\n" : " ")
    }

    static func utterance(_ text: String, voice: VoiceChoice, speed: Double) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: text)
        let locale = voice.locale(for: text)
        let available = AVSpeechSynthesisVoice.speechVoices().filter{$0.language == locale && $0.quality.rawValue > AVSpeechSynthesisVoiceQuality.default.rawValue}
        utterance.voice = available.max(by:{$0.quality.rawValue < $1.quality.rawValue}) ?? AVSpeechSynthesisVoice(language: locale)
        let normal = AVSpeechUtteranceDefaultSpeechRate
        utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate, max(AVSpeechUtteranceMinimumSpeechRate, normal + Float(log2(speed)) * 0.16))
        return utterance
    }
}

@MainActor final class Reader: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    enum State {case stopped, playing, paused}
    private lazy var synth: AVSpeechSynthesizer = {let s=AVSpeechSynthesizer(); s.delegate=self;return s}()
    private var jobs = [ObjectIdentifier:(Int,Int)]()
    private var length = 0
    private(set) var state = State.stopped
    var changed: (State, Double) -> Void = {_,_ in}
    private var progress = 0.0

    private var player:AVAudioPlayer?
    private var prepared:AVAudioPlayer?
    private var phrases:[Phrase] = []
    private var next = 0
    private var completed = 0
    private var spokenCount = 0
    private var rendering = false
    private var run = 0
    private var speed = 1.1
    private var timer:Timer?
    private var modelSpeed = 1.1
    private var systemMode = false
    var mutedForTesting = false
    var failed: (String)->Void = {_ in}
    func start(_ text: String, voice: VoiceChoice, speed: Double, hindi:NeuralVoice = .rohan) {
        stop()
        guard voice.neural else {system(text,voice:voice,speed:speed);return}
        phrases = Phrase.split(text,choice:voice,hindi:hindi)
        guard !phrases.isEmpty else {failed("No words to read.");return}
        length = phrases.reduce(0){$0 + $1.text.utf16.count}
        self.speed = speed
        modelSpeed = min(1.35,max(0.8,speed))
        state = .playing
        changed(state,0)
        pump()
    }
    func changeSpeed(_ value:Double) -> Bool {
        guard !systemMode else {return false}
        speed = value
        player?.rate = Float(speed/modelSpeed)
        return true
    }
    private func pump() {
        guard state != .stopped else {return}
        if player == nil, let audio = prepared {
            prepared = nil
            player = audio
            audio.delegate = self
            audio.rate = Float(speed/modelSpeed)
            if state == .playing && !audio.play() {stop();failed("Audio playback failed. Check the selected sound output.");return}
            if timer == nil {
                timer = Timer.scheduledTimer(withTimeInterval:0.12,repeats:true) { [weak self] _ in
                    Task { @MainActor in self?.tick() }
                }
            }
        }
        guard prepared == nil, !rendering, next < phrases.count else {return}
        let token = run, phrase = phrases[next], rate = modelSpeed, muted = mutedForTesting
        next += 1
        rendering = true
        VoiceBank.shared.queue.async { [weak self] in
            let audio = VoiceBank.shared.render(phrase,speed:rate).flatMap {try? AVAudioPlayer(data:$0)}
            audio?.enableRate = true
            if muted {audio?.volume = 0}
            audio?.prepareToPlay()
            DispatchQueue.main.async { [weak self] in
                guard let self,self.run == token else {return}
                self.rendering = false
                guard let audio else {
                    let remaining = self.phrases[self.completed...].map(\.text).joined(separator:"\n")
                    let wasPaused = self.state == .paused
                    self.stop()
                    self.failed("Natural voice unavailable. Using Mac voice.")
                    self.system(remaining,voice:.auto,speed:self.speed)
                    if wasPaused {self.toggle()}
                    return
                }
                self.prepared = audio
                self.pump()
            }
        }
    }
    private func tick(){
        guard state == .playing, let player, player.duration > 0, completed < phrases.count else {return}
        let n = phrases[completed].text.utf16.count
        let before = spokenCount
        progress = min(1,(Double(before)+Double(n)*player.currentTime/player.duration)/Double(length))
        changed(state,progress)
    }
    nonisolated func audioPlayerDidFinishPlaying(_ player:AVAudioPlayer,successfully flag:Bool){
        let id = ObjectIdentifier(player)
        DispatchQueue.main.async { [weak self] in
            guard let self, let active = self.player, ObjectIdentifier(active) == id else {return}
            self.player = nil
            self.spokenCount += self.phrases[self.completed].text.utf16.count
            self.completed += 1
            if self.completed == self.phrases.count {self.stop()} else {self.pump()}
        }
    }
    private func system(_ text:String,voice:VoiceChoice,speed:Double){
        systemMode = true
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else {return}
        length = lines.reduce(0){$0 + $1.utf16.count}
        var offset = 0
        state = .playing
        changed(state,0)
        for line in lines {
            let utterance = Engine.utterance(line, voice: voice, speed: speed)
            let n = line.utf16.count
            jobs[ObjectIdentifier(utterance)] = (offset,n)
            offset += n
            synth.speak(utterance)
        }
    }
    func stop() {
        run += 1
        timer?.invalidate()
        timer = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        prepared = nil
        rendering = false
        phrases.removeAll()
        next = 0
        completed = 0
        spokenCount = 0
        jobs.removeAll()
        if systemMode {synth.stopSpeaking(at: .immediate)}
        systemMode = false
        state = .stopped
        progress = 0
        changed(state,0)
    }
    func toggle() {
        if !systemMode {
            if state == .playing {player?.pause(); state = .paused}
            else if state == .paused {state = .playing;player?.play();pump()}
            changed(state,progress)
            return
        }
        if state == .playing, synth.pauseSpeaking(at: .immediate) {state = .paused}
        else if state == .paused, synth.continueSpeaking() { state = .playing }
        changed(state,progress)
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange, utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        DispatchQueue.main.async { [weak self] in
            guard let self, let job = self.jobs[id] else {return}
            self.progress = Double(job.0 + range.location + range.length) / Double(self.length)
            self.changed(self.state,self.progress)
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.jobs.removeValue(forKey: id) != nil, self.jobs.isEmpty else {return}
            self.state = .stopped
            self.progress = 0
            self.changed(.stopped,0)
        }
    }
}

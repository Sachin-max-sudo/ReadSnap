import Foundation
import AVFoundation

enum NeuralVoice:String {
    case rohan, priyamvada, lessac
}

enum LocalSpeech {
    static let names:Set<String> = {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath:"/usr/bin/say")
        p.arguments = ["-v","?"]
        p.standardOutput = pipe
        do { try p.run() } catch { return [] }
        let list = String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
        p.waitUntilExit()
        return Set(list.components(separatedBy:.newlines).filter{$0.contains("en_IN") || $0.contains("hi_IN")}.compactMap{$0.split(separator:" ").first.map(String.init)})
    }()
    static func render(_ input:String,name:String,speed:Double) -> Data? {
        guard names.contains(name) else { return nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".aiff")
        defer { try? FileManager.default.removeItem(at:file) }
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath:"/usr/bin/say")
        p.arguments = ["-v",name,"-r",String(Int(162*speed)),"-o",file.path]
        p.standardInput = pipe
        let text = input.replacingOccurrences(of:"[[",with:" ").replacingOccurrences(of:"]]",with:" ")
        do {
            try p.run()
            try pipe.fileHandleForWriting.write(contentsOf:Data(text.utf8))
            try pipe.fileHandleForWriting.close()
            p.waitUntilExit()
            return p.terminationStatus == 0 ? try Data(contentsOf:file) : nil
        } catch { return nil }
    }
}

struct Phrase {
    var macName:String? = nil
    let text:String
    let model:NeuralVoice

    static func split(_ input:String, choice:VoiceChoice, hindi:NeuralVoice) -> [Phrase] {
        let model:NeuralVoice = choice == .lessac ? .lessac : choice == .rohan ? .rohan : choice == .priyamvada ? .priyamvada : hindi
        let indian = choice == .lekha || (choice.macName == nil && model != .lessac)
        let context = indian && RomanHindi.matches(input)
        let personal = RomanHindi.custom(UserDefaults.standard.string(forKey:"pronunciations") ?? "")
        var phrases:[Phrase] = []
        var working = ""
        func finish(){
            let text = working.trimmingCharacters(in:.whitespaces)
            if text.contains(where:{$0.isNumber || $0.isLetter}) {phrases.append(Phrase(macName:choice.macName,text:text,model:model))}
            working = ""
        }
        var numbered = false
        for row in input.components(separatedBy:.newlines){
            let line = row.trimmingCharacters(in:.whitespaces)
            guard !line.isEmpty else {finish();numbered = false;continue}
            let heading = line == line.uppercased() && line.count < 45 && line.contains(where:{$0.isLetter}) && !line.contains(where:{$0.isNumber})
            let listItem = RomanHindi.numberPrefix.firstMatch(in:line,range:NSRange(line.startIndex...,in:line)) != nil
            if heading || listItem || line.hasPrefix("•") || (numbered && line.first?.isUppercase == true && working.last != ",") {finish()}
            if heading {numbered = false}
            if listItem {numbered = true}
            var speech = indian ? RomanHindi.spoken(line,context:context,personal:personal) : line
            if choice == .rishi && speech.unicodeScalars.contains(where:{(0x900...0x97f).contains($0.value)}) {
                speech = speech.applyingTransform(.toLatin,reverse:false)?.applyingTransform(.stripDiacritics,reverse:false) ?? speech
            }
            if listItem && indian {speech = RomanHindi.numberPrefix.stringByReplacingMatches(in:speech,range:NSRange(speech.startIndex...,in:speech),withTemplate:"$1, ")}
            for word in speech.split(whereSeparator:\.isWhitespace){
                let cap = phrases.isEmpty ? 108 : 180
                if !working.isEmpty, working.count + word.count > cap {finish()}
                var tail = word
                while tail.count > 160 {working = String(tail.prefix(160));finish();tail = tail.dropFirst(160)}
                if !working.isEmpty {working += " "}
                working += tail
                if let last = word.last, "!?।".contains(last) || (last == "." && !word.first!.isNumber) || (",;:".contains(last) && working.count > cap/2) {finish()}
            }
            if heading || working.last == ":" {finish()}
        }
        finish()
        return phrases
    }
}

enum RomanHindi {
    static let numberPrefix = try! NSRegularExpression(pattern:#"^([0-9]{1,3})[.)]\s+"#)
    private static let marks = try! NSRegularExpression(pattern:#"\b([A-Za-z]+)\b"#)
    private static let ocrAI = try! NSRegularExpression(pattern:#"\b([Ww]ith|[Gg]enerative|[Oo]pen|[Uu]sing) Al\b"#)
    private static func load(_ name:String, separator:Character = "\t") -> [String:String] {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("Voices/"+name),
              let raw = try? String(contentsOf:url,encoding:.utf8) else {return [:]}
        var table:[String:String] = [:]
        for line in raw.split(separator:"\n") where line.first != "#" {
            let pair = line.split(separator:separator,maxSplits:1)
            if pair.count == 2 {table[String(pair[0])] = String(pair[1])}
        }
        return table
    }
    static let hi = load("Dakshina.tsv")
    static let en = load("English.tsv")
    static let local = load("India.txt",separator:" ")
    static func warmUp(){
        DispatchQueue.global(qos:.userInitiated).async { _ = local.count + hi.count + en.count }
    }
    static func custom(_ source:String)->[String:String] {
        var dictionary:[String:String] = [:]
        for row in source.split(separator:"\n") {
            let pair = row.split(separator:"=",maxSplits:1).map{$0.trimmingCharacters(in:.whitespaces)}
            if pair.count == 2 && !pair[0].isEmpty && !pair[1].isEmpty { dictionary[pair[0].lowercased()] = pair[1] }
        }
        return dictionary
    }
    private static let markers = Set((try? String(contentsOf:Bundle.main.resourceURL!.appendingPathComponent("Voices/markers.txt"), encoding:.utf8))?.split(separator:" ").map(String.init) ?? [])
    static func matches(_ text:String)->Bool {
        if text.unicodeScalars.contains(where:{(0x0900...0x097f).contains($0.value)}) {return true}
        let tokens=text.lowercased().split(whereSeparator:{!$0.isLetter})
        var n=0
        for token in tokens {
            let word=String(token)
            if markers.contains(word) || (((word.count>3 && words[word] != nil) || (word.count>2 && hi[word] != nil)) && en[word] == nil && local[word] == nil) {
                n += 1
                if n>=2 || (tokens.count<=6 && !["mere","hum","kar"].contains(word)) {return true}
            }
        }
        return false
    }
    private static let words = load("roman.tsv")
    private static let pairs = load("pairs.tsv")
    private static let letterNames = ["ए","बी","सी","डी","ई","एफ़","जी","एच","आई","जे","के","एल","एम","एन","ओ","पी","क्यू","आर","एस","टी","यू","वी","डब्ल्यू","एक्स","वाई","ज़ेड"]
    private static let acronyms:Set<String> = ["IT","HR","UI","UX","GST","UPI","OTP","API","CSV","HTML","CSS","URL","PIN","CEO","BJP","IPL","IAS","CEO","IIT","MBA","MBBS","USB","EMI","ATM","SMS"]
    private static let englishMarkers:Set<String> = ["the","theirs","your","my","this","that","and","for","where","on","they","at","any","or","will","how","has","have","then","when","them","from","with","would","you","we","can","what","by","as","was","it","these"]
    static func spoken(_ raw:String,context:Bool,personal:[String:String]) ->String {
        let adjusted = raw.replacingOccurrences(of:" / ",with:", ").replacingOccurrences(of:#"(?i)\b(bol|padh|dekh|kar|sun|samajh|samjh|chal|mil|aa|ja) (nahi|nhi|nahin) pata\b"#,with:"$1 $2 paata",options:.regularExpression)
        let line = ocrAI.stringByReplacingMatches(in:adjusted,range:NSRange(adjusted.startIndex...,in:adjusted),withTemplate:"$1 AI")
        let englishCount = line.lowercased().split(whereSeparator:{!$0.isLetter}).filter{englishMarkers.contains(String($0))}.count
        let roman = matches(line) || (context && englishCount < 2)
        let hits = marks.matches(in:line,range:NSRange(line.startIndex...,in:line))
        var start = line.startIndex
        var result = ""
        let keys=[""]+hits.map{(line as NSString).substring(with:$0.range).lowercased()}+[""]
        for (i,match) in hits.enumerated() {
            guard let range = Range(match.range,in:line) else {continue}
            result += line[start..<range.lowerBound]
            start = range.upperBound
            let token = String(line[range]), key = token.lowercased()
            if let custom = personal[key] {result += custom;continue}
            if acronyms.contains(token) {
                result += token.utf8.map{letterNames[Int($0)-65]}.joined(separator:" ")
                continue
            }
            if token == "I" {result += "आई";continue}
            if roman,let word = pairs[key+">"+keys[i+2]] ?? pairs[keys[i]+"<"+key] {result += word;continue}
            if roman,let word = words[key] {result += word;continue}
            if let word = local[key] {result += word;continue}
            if roman,let word = hi[key], key.count>2 {result += word;continue}
            if let word = en[key] ?? hi[key] {result += word;continue}
            if token.count<=5, token == token.uppercased() {
                result += token.utf8.map{letterNames[Int($0)-65]}.joined(separator:" ")
            } else {result += token}
        }
        result += line[start...]
        return result.replacingOccurrences(of:"(",with:", ").replacingOccurrences(of:")",with:" ").replacingOccurrences(of:"&",with:roman ? " और " : " ऐंड ").replacingOccurrences(of:"*",with:" ").replacingOccurrences(of:"•",with:" ").replacingOccurrences(of:"_",with:" ")
    }
}

// Run all calls on a single serial queue. The phonemizer maintains process-wide state.
final class VoiceBank {
    static let shared = VoiceBank()
    let queue = DispatchQueue(label:"local.bolsnap.voices",qos:.userInitiated)
    private var handles = [NeuralVoice:OpaquePointer]()
    private let root:URL
    init(directory:URL? = nil) {
        root = directory ?? Bundle.main.resourceURL!.appendingPathComponent("Voices")
    }
    func warm(_ model:NeuralVoice) {
        queue.async { _ = self.load(model) }
    }
    private func load(_ model:NeuralVoice) -> OpaquePointer? {
        if let cached = handles[model] {return cached}
        let file = root.appendingPathComponent(model.rawValue+".onnx").path
        let tokens = root.appendingPathComponent(model.rawValue+".txt").path
        let data = root.appendingPathComponent("espeak-ng-data").path
        guard [file,tokens,data].allSatisfy({FileManager.default.fileExists(atPath:$0)}) else {return nil}
        let handle = file.withCString { f in tokens.withCString { t in data.withCString { d in
            var cfg = SherpaOnnxOfflineTtsConfig()
            cfg.model.vits.model = f
            cfg.model.vits.tokens = t
            cfg.model.vits.data_dir = d
            cfg.model.vits.noise_scale = 0.46
            cfg.model.vits.noise_scale_w = 0.25
            cfg.model.vits.length_scale = 1
            cfg.model.num_threads = 3
            cfg.max_num_sentences = 1
            cfg.silence_scale = 0.8
            return SherpaOnnxCreateOfflineTts(&cfg)
        }}}
        handles[model] = handle
        return handle
    }
    func render(_ phrase:Phrase, speed:Double) -> Data? {
        if let name = phrase.macName {return LocalSpeech.render(phrase.text,name:name,speed:speed)}
        guard let handle = load(phrase.model) else {return nil}
        var config = SherpaOnnxGenerationConfig()
        config.speed = Float(speed)
        config.silence_scale = 0.82
        var spoken = phrase.text.trimmingCharacters(in:.whitespacesAndNewlines)
        // A trailing pause preserves the last consonant on the Hindi model.
        if phrase.model != .lessac {
            if spoken.hasSuffix("।") {spoken.removeLast()}
            if spoken.hasSuffix("स्टेज") || spoken.hasSuffix("लिंक") || spoken.hasSuffix("सिग्नेचर") { spoken += "," }
            else if let last = spoken.last, !".?!:;,".contains(last) { spoken += "." }
        }
        guard let ptr = SherpaOnnxOfflineTtsGenerateWithConfig(handle,spoken,&config,nil,nil) else {return nil}
        defer {SherpaOnnxDestroyOfflineTtsGeneratedAudio(ptr)}
        let wave = ptr.pointee
        guard wave.n > 0, let samples = wave.samples else {return nil}
        let n = Int(wave.n)
        var end = n
        while end > 0 && abs(samples[end-1]) < 0.003 {end -= 1}
        end = min(n,end+Int(wave.sample_rate)/6)
        var pcm = [Int16](repeating:0,count:end)
        for i in 0..<end {
            pcm[i] = Int16(max(-32767,min(32767,samples[i]*31600)))
        }
        var data = Data()
        func tag(_ name:String) {data.append(contentsOf:name.utf8)}
        func put<T:FixedWidthInteger>(_ value:T) {
            var le = value.littleEndian
            withUnsafeBytes(of:&le){data.append(contentsOf:$0)}
        }
        tag("RIFF");put(UInt32(end*2+36));tag("WAVEfmt ");put(UInt32(16))
        put(UInt16(1));put(UInt16(1));put(wave.sample_rate);put(wave.sample_rate*2)
        put(UInt16(2));put(UInt16(16));tag("data");put(UInt32(end*2))
        pcm.withUnsafeBytes {data.append(contentsOf:$0)}
        return data
    }
}

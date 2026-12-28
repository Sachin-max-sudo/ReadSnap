import AVFoundation
import AppKit

@main struct PlaybackTests {
    @MainActor static func main() async throws {
        let english = "Select any text on your screen and listen to it."
        let hindi = "नमस्ते, अब आप स्क्रीन पर लिखा हुआ कोई भी वाक्य सुन सकते हैं।"
        let roman = "Mere ko ye bahut slow lag raha hai, isko fast banao."
        let all = Phrase.split([hindi,english,roman].joined(separator:"\n"),choice:.auto,hindi:.rohan)
        precondition(all.map(\.model) == [.rohan,.rohan,.rohan])
        precondition(all[1].text.contains("लिसन टू इट"))
        print("Language check",all.map(\.text))
        precondition(Phrase.split("This sentence\nwraps to a new line.",choice:.auto,hindi:.rohan).count == 1)
        precondition(RomanHindi.spoken("Purana data jodna",context:false,personal:[:]) == "पुराना डेटा जोड़ना")
        precondition(RomanHindi.spoken("Poster ke liye photo crop",context:false,personal:[:]) == "पोस्टर के लिए फोटो क्रॉप")
        precondition(RomanHindi.spoken("Contacts ki list",context:false,personal:[:]) == "कॉन्टैक्ट्स की लिस्ट")
        precondition(RomanHindi.spoken("Use this app",context:false,personal:[:]) == "यूज़ दिस ऐप")
        precondition(RomanHindi.spoken("Amit",context:true,personal:["amit":"अमित"]) == "अमित")
        precondition(RomanHindi.hi.count > 30000 && RomanHindi.en.count > 100000)
        let bank = VoiceBank.shared
        for (key,phrase) in [("hindi",all[0]),("english",all[1]),("hinglish",all[2]),("alternate",Phrase(text:hindi,model:.priyamvada))] {
            for i in 0...1 {
                let start = Date()
                let data = bank.queue.sync { bank.render(phrase,speed:1.0) }
                guard let data else {fatalError("Missing audio for "+key)}
                let ms = Int(-1000*start.timeIntervalSinceNow)
                let player = try AVAudioPlayer(data:data)
                precondition(player.duration > 0.8)
                print("Audio",key,i,ms,"ms. Duration",player.duration)
                try data.write(to:URL(fileURLWithPath:key+".wav"))
            }
        }
        let reader = Reader()
        reader.mutedForTesting = true
        var maxProgress = 0.0
        reader.failed = {message in fatalError(message)}
        reader.changed = {state,p in maxProgress = max(maxProgress,p)}
        reader.start("Hello everyone.\nनमस्ते भारत।",voice:.auto,speed:1.0)
        try await Task.sleep(nanoseconds:450_000_000)
        reader.toggle()
        precondition(reader.state == .paused)
        try await Task.sleep(nanoseconds:180_000_000)
        precondition(reader.changeSpeed(1.3))
        reader.toggle()
        for _ in 0..<100 {
            if reader.state == .stopped {break}
            try await Task.sleep(nanoseconds:100_000_000)
        }
        print("Progress",maxProgress,"state",reader.state)
        precondition(maxProgress > 0.7 && reader.state == .stopped)
        reader.start(english,voice:.auto,speed:1.0)
        reader.stop()
        try await Task.sleep(nanoseconds:350_000_000)
        precondition(reader.state == .stopped)
        print("Playback passed")
    }
}

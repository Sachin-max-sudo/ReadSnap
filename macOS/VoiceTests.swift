import AVFoundation
@main struct VoiceTests {
 static func main() throws {
    precondition(VoiceChoice.maleIndia == [.aman,.rishi,.rohan])
    precondition(VoiceChoice.femaleIndia == [.tara,.lekha,.priyamvada])
    for v in VoiceChoice.maleIndia + VoiceChoice.femaleIndia {
        precondition(v.available)
        for t in ["Your meeting starts at ten.", "Kal subah please time par aana.", "आपकी मीटिंग सुबह दस बजे है।"] {
            let phrase = Phrase.split(t,choice:v,hindi:.rohan)[0]
            let data = VoiceBank.shared.render(phrase,speed:1)!
            let duration = try AVAudioPlayer(data:data).duration
            print(v.label,duration)
            precondition(duration > 0.4)
        }
    }
 }
}

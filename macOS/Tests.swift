import AppKit
import AVFoundation
@main struct Check {
    static func main() throws {
        let bh = "नमस्ते भारत"
        let en = "Select text and listen"
        for sample in [en,bh,en+"\n"+bh,""] {
            let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:820,pixelsHigh:200,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
            NSColor.white.setFill()
            NSRect(x:0,y:0,width:820,height:200).fill()
            (sample as NSString).draw(in:NSRect(x:20,y:0,width:780,height:178),withAttributes:[.font:NSFont.systemFont(ofSize:50),.foregroundColor:NSColor.black])
            NSGraphicsContext.restoreGraphicsState()
            do {
                let read = try Engine.recognize(rep.cgImage!,mode:.auto,keepLines:true)
                precondition(read == sample && !sample.isEmpty)
                print("OCR passed",read)
            } catch ReadingError.empty where sample.isEmpty {print("Blank image passed")}
        }
        for sample in [bh,en] {
            let synth = AVSpeechSynthesizer()
            let utterance = Engine.utterance(sample, voice:.auto, speed:1)
            var frames = 0
            var finished = false
            synth.write(utterance) { buffer in
                guard let pcm = buffer as? AVAudioPCMBuffer else {return}
                let count = Int(pcm.frameLength)
                DispatchQueue.main.async {
                    frames += count
                    if count == 0 {finished = true}
                }
            }
            let cutoff = Date().addingTimeInterval(8)
            while !finished && Date() < cutoff {RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
            precondition(frames > 1000)
            print("Voice",utterance.voice?.name ?? "-",frames,"frames")
        }
    }
}

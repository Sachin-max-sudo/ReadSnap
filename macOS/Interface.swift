import SwiftUI

let ink = Color(red:0.16,green:0.14,blue:0.23)
let secondaryInk = Color(red:0.40,green:0.39,blue:0.46)
let paper = Color(red:0.972,green:0.966,blue:0.953)
let coral = Color(red:1,green:0.58,blue:0.40)
let line = ink.opacity(0.1)
let green = Color(red:0.08,green:0.45,blue:0.36)

struct Wave: View {
    var body: some View {
        Canvas {context,size in
            let center = CGPoint(x:size.width/2,y:size.height/2)
            for x in stride(from:CGFloat(0),to:size.width,by:10) {
                for y in stride(from:CGFloat(0),to:size.height,by:10) {
                    let distance = hypot(x-center.x,y-center.y)
                    context.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.6,height:1.6)),with:.color(.white.opacity(max(0,0.24-distance/520))))
                }
            }
            let glow = Path(ellipseIn:CGRect(x:center.x-108,y:center.y-108,width:216,height:216))
            context.fill(glow,with:.radialGradient(Gradient(colors:[coral.opacity(0.23),.clear]),center:center,startRadius:0,endRadius:106))
            context.translateBy(x:center.x,y:center.y)
            let bars:[CGFloat] = [4,9,17,29,15,43,67,28,51,88,54,26,38,16,24,11,5]
            for (i,h) in bars.enumerated(){
                let x = CGFloat(i-8)*9
                let bar = Path(roundedRect: CGRect(x:x-2.7,y:-h/2,width:5.4,height:h),cornerRadius:2.7)
                context.fill(bar,with:.linearGradient(Gradient(colors:[Color(red:1,green:0.84,blue:0.52),coral,Color(red:1,green:0.43,blue:0.47)]),startPoint:CGPoint(x:0,y:-43),endPoint:CGPoint(x:0,y:43)))
            }
            for a in [CGFloat(-1),1] {
                for b in [CGFloat(-1),1] {
                    var corner = Path()
                    corner.move(to:CGPoint(x:a*62,y:b*52))
                    corner.addLine(to:CGPoint(x:a*78,y:b*52))
                    corner.addQuadCurve(to:CGPoint(x:a*86,y:b*44),control:CGPoint(x:a*86,y:b*52))
                    corner.addLine(to:CGPoint(x:a*86,y:b*29))
                    context.stroke(corner,with:.color(.white.opacity(0.9)),style:StrokeStyle(lineWidth:2.5,lineCap:.round))
                }
            }
        }.overlay {
            Image(systemName:"cursorarrow").font(.system(size:32,weight:.bold)).foregroundStyle(.white)
                .shadow(color:ink,radius:2).offset(x:88,y:55)
        }.accessibilityHidden(true)
    }
}

struct Tap: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).opacity(configuration.isPressed ? 0.65 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
struct SmallButton:View {
    let symbol:String
    let title:String
    var iconOnly = false
    var action: () -> Void
    private var hover = SwiftUI.State<Bool>(initialValue:false)
    @Environment(\.isEnabled) var enabled
    var body: some View {
        Button(action:action) {
            HStack(spacing:5) {
                Image(systemName:symbol)
                if !iconOnly {Text(title)}
            }.font(.system(size:13,weight:.medium)).padding(.horizontal,8).frame(height:29)
                .foregroundStyle(ink.opacity(enabled ? 0.86 : 0.32))
                .background(hover.wrappedValue && enabled ? ink.opacity(0.07) : .clear,in:RoundedRectangle(cornerRadius:7))
        }.buttonStyle(Tap()).onHover{hover.wrappedValue = $0}.help(title).accessibilityLabel(title)
    }
}

struct VoiceOptions: View {
    @ObservedObject var c:Control
    private func choices(_ voices:[VoiceChoice]) -> some View {
        ForEach(voices,id:\.self) { v in
            Button { c.chooseVoice(v) } label: {
                if c.selectedVoice == v {Label(v.label,systemImage:"checkmark")} else {Text(v.label)}
            }
        }
    }
    var body:some View {
        Section("Male · India") {choices(VoiceChoice.maleIndia)}
        Section("Female · India") {choices(VoiceChoice.femaleIndia)}
        Menu("Other voices") {choices([.lessac,.india,.hindi,.us,.uk])}
    }
}

struct Options: View {
    @ObservedObject var c:Control
    var body:some View {
        VStack(alignment:.leading,spacing:17){
            Text("Settings").font(.title3.bold())
            if c.authorized {
                Toggle("Use the macOS screen picker",isOn:$c.preferPicker)
            } else {
                Text("Select area uses the macOS screen picker. For one-step selection, allow ReadSnap in Screen & System Audio Recording.").fixedSize(horizontal:false,vertical:true)
                Button(c.requested ? "Open System Settings" : "Enable direct selection", action:c.requestDirectAccess)
                if c.requested {
                    Text("If the switch is already on, remove the old ReadSnap entry, add this copy and reopen the app.").foregroundStyle(secondaryInk).fixedSize(horizontal:false,vertical:true)
                }
            }
            Divider()
            Picker("Text recognition",selection:$c.mode) {
                ForEach(Recognition.allCases,id:\.self){ Text($0.rawValue).tag($0) }
            }
            HStack {
                Text("Voice")
                Menu(c.selectedVoice.label) { VoiceOptions(c:c) }
                Button("Preview",action:c.previewVoice).disabled(c.busy)
            }
            Button("Pronunciations…",action:c.editPronunciations)
            Toggle("Keep line breaks",isOn:$c.keepLines)
            Toggle("Show reader after every capture",isOn:$c.showAfter)
            Divider()
            Picker("Select area",selection:Binding(get:{c.shortcut},set:c.changeShortcut)) {
                ForEach(HotKeys.choices,id:\.self){Text($0).tag($0)}
            }
            Toggle("Keep shortcut active after Quit",isOn:$c.keepShortcut)
            if !c.shortcutOK {Text("Shortcut in use. Choose another one.").foregroundStyle(.red)}
            HStack { Text("Stop speech"); Spacer(); Text(c.stopOK ? "⌥⌘S" : "Unavailable") }
            Divider()
            Label("Processed on this Mac",systemImage:"lock.shield").fontWeight(.semibold)
            Text("ReadSnap keeps the current text in memory. Auto-copy replaces your clipboard after recognition.").foregroundStyle(secondaryInk).fixedSize(horizontal:false,vertical:true)
            HStack {Spacer(); Button("Done"){c.showSettings = false}.keyboardShortcut(.defaultAction)}
        }.frame(width:294).padding(22).foregroundStyle(ink).tint(ink).preferredColorScheme(.light)
    }
}

struct Home: View {
    @ObservedObject var c: Control
    private static let appSymbol: NSImage = {
        if let url = Bundle.main.url(forResource:"ReadSnap",withExtension:"icns"), let image = NSImage(contentsOf:url) {return image}
        return NSApp.applicationIconImage
    }()
    var header: some View {
        HStack(spacing:6){
            Image(nsImage:Self.appSymbol).resizable().frame(width:40,height:40)
            Text("ReadSnap").font(.system(size:23,weight:.bold,design:.rounded))
            Spacer()
            if !c.authorized {
                SmallButton(symbol:"display",title:c.requested ? "Screen settings" : "Enable direct",action:c.requestDirectAccess).disabled(c.busy)
            }
            SmallButton(symbol:"photo",title:"Open image",action:c.openImage).disabled(c.busy)
            SmallButton(symbol:"gearshape",title:"Settings",iconOnly:true){c.showSettings.toggle()}
                .popover(isPresented:$c.showSettings,arrowEdge:.bottom){Options(c:c)}
        }
    }
    var banner:some View {
        VStack(spacing:0) {
            HStack(spacing:0){
                VStack(alignment:.leading,spacing:9){
                    Text("Read from screen").font(.system(size:26,weight:.bold,design:.rounded)).foregroundStyle(.white)
                    Text(c.authorized && !c.preferPicker ? "Drag over text to hear it aloud." : "Choose a screen, then drag over text.").font(.system(size:14)).foregroundStyle(.white.opacity(0.79))
                    Button(action:c.select){
                        HStack(spacing:9) {
                            Image(systemName:"viewfinder").font(.system(size:17,weight:.semibold))
                            Text(c.busy ? "Reading…" : "Select area").font(.system(size:15,weight:.semibold))
                            if c.shortcutOK {
                                Text(c.shortcut).font(.system(size:13,weight:.medium)).padding(.vertical,3).padding(.horizontal,6)
                                    .background(ink.opacity(0.10),in:RoundedRectangle(cornerRadius:5))
                            }
                        }.padding(.horizontal,16).frame(height:44)
                        .background(LinearGradient(colors:[Color(red:1,green:0.72,blue:0.49),coral],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:12))
                    }.buttonStyle(Tap()).disabled(c.busy).padding(.top,10)
                }.fixedSize().padding(.leading,26)
                Spacer(minLength:0)
                Wave().frame(maxWidth:250).padding(.trailing,10)
            }.frame(height:175)
             .background(LinearGradient(colors:[ink,Color(red:0.24,green:0.21,blue:0.33)],startPoint:.leading,endPoint:.trailing))
            HStack(spacing:22){
                Toggle(isOn:$c.automaticRead){Label("Auto-speak",systemImage:"speaker.wave.2")}.frame(maxWidth:.infinity)
                Divider().frame(height:22)
                Toggle(isOn:$c.automaticCopy){Label("Auto-copy",systemImage:"doc.on.doc")}.frame(maxWidth:.infinity)
            }.font(.system(size:14,weight:.medium)).toggleStyle(.switch).tint(green).padding(.horizontal,24).frame(height:59)
        }.background(.white).clipShape(RoundedRectangle(cornerRadius:19)).overlay(RoundedRectangle(cornerRadius:19).stroke(line,lineWidth:1))
    }
    var reader: some View {
        VStack(spacing:0) {
            HStack(spacing:3){
                Text("Reader").font(.system(size:16,weight:.semibold))
                Spacer()
                if !c.notice.isEmpty {
                    Text(c.notice).font(.system(size:12,weight:.medium)).foregroundStyle(green)
                }
                SmallButton(symbol:"doc.on.clipboard",title:"Paste",action:c.paste).disabled(c.busy)
                SmallButton(symbol:"doc.on.doc",title:"Copy",action:c.copy).disabled(!c.hasText || c.busy)
                SmallButton(symbol:"trash",title:"Clear text",iconOnly:true){c.edit("")}.disabled(c.text.isEmpty || c.busy)
            }.padding(.leading,19).padding(.trailing,10).frame(height:52)
            line.frame(height:1)
            ZStack(alignment:.topLeading){
                TextEditor(text:Binding(get:{c.text},set:c.edit))
                    .font(.system(size:17)).lineSpacing(4).scrollContentBackground(.hidden)
                    .disabled(c.busy).padding(.horizontal,14).padding(.vertical,14).tint(ink)
                if c.text.isEmpty {
                    Text("Selected text will appear here. You can also type or paste.")
                        .font(.system(size:16)).foregroundStyle(secondaryInk).padding(.top,15).padding(.horizontal,19)
                        .allowsHitTesting(false)
                }
            }.frame(minHeight:94,maxHeight:.infinity)
            HStack {
                if c.busy {ProgressView().controlSize(.small); Text("Looking for text…")}
                else if !c.warning.isEmpty { Image(systemName:"exclamationmark.circle"); Text(c.warning).lineLimit(3) }
                else if !c.shortcutOK {Text("Shortcut in use. Choose another in Settings.")}
                else {Text("\(c.count) \(c.count == 1 ? "word" : "words")")}
                Spacer()
                if c.state != .stopped {Text(c.state == .paused ? "Paused" : "Reading").foregroundStyle(green)}
            }.font(.system(size:12,weight:.medium)).foregroundStyle(c.warning.isEmpty ? secondaryInk : Color.red).padding(.horizontal,19).padding(.bottom,12)
            GeometryReader {g in
                ZStack(alignment:.leading) {line; coral.frame(width:g.size.width*c.progress)}
            }.frame(height:c.state == .stopped ? 1 : 3)
            player
        }.background(.white).clipShape(RoundedRectangle(cornerRadius:19)).overlay(RoundedRectangle(cornerRadius:19).stroke(line,lineWidth:1))
    }
    var player: some View {
        HStack(spacing:10) {
            Button(action:c.play) {
                HStack(spacing:7){
                    Image(systemName:c.state == .playing ? "pause.fill" : "play.fill").font(.system(size:12))
                    Text(c.state == .playing ? "Pause" : (c.state == .paused ? "Resume" : "Speak"))
                        .font(.system(size:14,weight:.semibold))
                }.foregroundStyle(.white).frame(width:100,height:39).background(ink,in:Capsule())
            }.disabled(!c.hasText || c.busy).opacity(c.hasText ? 1 : 0.45).buttonStyle(Tap())
            SmallButton(symbol:"stop.fill",title:"Stop",iconOnly:true){c.speaker.stop()}.disabled(c.state == .stopped)
            Spacer()
            Menu {
                Button("Preview "+c.selectedVoice.label,action:c.previewVoice).disabled(c.busy)
                VoiceOptions(c:c)
            } label: {Label(c.selectedVoice.label,systemImage:"person.wave.2")}
                .menuStyle(.borderlessButton).fixedSize().help("Choose a neural or Mac voice")
            Divider().frame(height:18).padding(.horizontal,4)
            Menu {
                ForEach([0.7,0.8,0.9,1.0,1.1,1.2,1.3,1.5,1.8,2.0],id:\.self) {rate in
                    Button(String(format:"%.1f×",rate)){ c.setRate(rate) }
                }
            } label:{Text(String(format:"%.1f×",c.speed))}
                .menuStyle(.borderlessButton).fixedSize().help("Reading speed")
        }.padding(.horizontal,18).frame(height:68)
    }
    var body: some View {
        VStack(spacing:16){
            header
            banner
            reader
        }.padding(.horizontal,22).padding(.top,9).padding(.bottom,22).frame(minWidth:540,minHeight:584)
            .background(paper).foregroundStyle(ink).font(.system(size:14)).preferredColorScheme(.light)
    }
}

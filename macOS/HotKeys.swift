import AppKit
import Carbon.HIToolbox
private let keySignature: UInt32 = 0x424F4C53
@MainActor final class HotKeys {
    static let shared = HotKeys()
    private var registered = [UInt32:EventHotKeyRef]()
    var action: (UInt32) -> Void = {_ in}
    static let choices = ["⇧⌘2","⇧⌘6","⌥⌘R"]
    private init() {
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{ _,event,_ in
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)
            guard status == noErr, id.signature == keySignature else {return OSStatus(eventNotHandledErr)}
            let number = id.id
            DispatchQueue.main.async { HotKeys.shared.action(number) }
            return noErr
        },1,&kind,nil,nil)
    }
    func bind(_ id:UInt32,_ key:Int,_ flags:Int) -> Bool {
        if let old = registered.removeValue(forKey:id) {UnregisterEventHotKey(old)}
        var ref:EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(key), UInt32(flags), EventHotKeyID(signature:keySignature,id:id),GetApplicationEventTarget(),0,&ref)
        if status == noErr {registered[id] = ref}
        return status == noErr
    }
    func releaseCapture(){if let ref = registered.removeValue(forKey:1){UnregisterEventHotKey(ref)}}
    func capture(_ choice:String) -> Bool {
        switch choice {
        case "⇧⌘6": return bind(1,kVK_ANSI_6,cmdKey | shiftKey)
        case "⌥⌘R": return bind(1,kVK_ANSI_R,cmdKey | optionKey)
        default: return bind(1,kVK_ANSI_2,cmdKey | shiftKey)
        }
    }
}


import Foundation

@main struct CaptureTests {
    static func main() {
        precondition(CaptureRoute.choose(authorized:false,forcePicker:false) == .picker)
        precondition(CaptureRoute.choose(authorized:true,forcePicker:false) == .direct)
        precondition(CaptureRoute.choose(authorized:true,forcePicker:true) == .picker)
        precondition(CaptureRoute.choose(authorized:false,forcePicker:true) == .picker)
        let display = CGRect(x:-1440,y:-150,width:1440,height:900)
        let selection = CGRect(x:-1240,y:-90,width:200,height:65)
        precondition(CaptureRoute.localRect(selection,display:display) == CGRect(x:200,y:60,width:200,height:65))
        precondition(CaptureRoute.localRect(CGRect(x:100,y:250,width:240,height:90),display:display) == nil)
        precondition(CaptureRoute.localRect(CGRect(x:-20,y:0,width:120,height:90),display:display) == CGRect(x:1420,y:150,width:20,height:90))
        print("Capture routes, secondary display coordinates, clipping and invalid selection passed.")
    }
}

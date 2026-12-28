package in.bolsnap.reader;

import android.accessibilityservice.AccessibilityService;
import android.app.KeyguardManager;
import android.content.Intent;
import android.graphics.Bitmap;
import android.hardware.HardwareBuffer;
import android.view.Display;
import android.view.accessibility.AccessibilityEvent;

/** One still image per visible, user-initiated request. No event subscriptions or view access. */
public final class QuickCapture extends AccessibilityService {
    private static QuickCapture connected;
    @Override protected void onServiceConnected(){super.onServiceConnected();connected=this;}
    @Override public boolean onUnbind(Intent intent){if(connected==this)connected=null;return super.onUnbind(intent);}
    @Override public void onDestroy(){if(connected==this)connected=null;super.onDestroy();}
    @Override public void onAccessibilityEvent(AccessibilityEvent event){}
    @Override public void onInterrupt(){}
    static boolean ready(){return connected!=null;}
    static void once(int session){
        QuickCapture s=connected;
        if(!CaptureActivity.waiting(session))return;
        if(s==null||s.getSystemService(KeyguardManager.class).isDeviceLocked()){
            CaptureActivity.deliver(session,null,"Unlock the phone and check Quick capture in Settings.");return;
        }
        try{
            s.takeScreenshot(Display.DEFAULT_DISPLAY,s.getMainExecutor(),new TakeScreenshotCallback(){
                @Override public void onSuccess(ScreenshotResult result){
                    Bitmap copy=null;
                    try(HardwareBuffer h=result.getHardwareBuffer()){
                        if(!CaptureActivity.waiting(session)||connected!=s||s.getSystemService(KeyguardManager.class).isDeviceLocked())return;
                        Bitmap hardware=Bitmap.wrapHardwareBuffer(h,result.getColorSpace());
                        if(hardware!=null){
                            try{copy=hardware.copy(Bitmap.Config.ARGB_8888,false);}
                            finally{hardware.recycle();}
                        }
                    }catch(RuntimeException|OutOfMemoryError ignored){}
                    CaptureActivity.deliver(session,copy,"Could not read this screen. Try a shared image.");
                }
                @Override public void onFailure(int code){
                    CaptureActivity.deliver(session,null,code==ERROR_TAKE_SCREENSHOT_INTERVAL_TIME_SHORT?
                        "Please wait a moment and select again.":"Screen unavailable. Protected screens cannot be read.");
                }
            });
        }catch(RuntimeException e){CaptureActivity.deliver(session,null,"Check Quick capture in Android Accessibility settings.");}
    }
}

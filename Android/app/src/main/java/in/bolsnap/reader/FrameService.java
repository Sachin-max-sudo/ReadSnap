package in.bolsnap.reader;

import android.app.*;
import android.content.*;
import android.content.pm.ServiceInfo;
import android.hardware.display.*;
import android.graphics.*;
import android.media.*;
import android.media.projection.*;
import android.os.*;
import java.nio.ByteBuffer;

/** A single consent result is consumed once. No persistent capture stream or disk files. */
public final class FrameService extends Service {
    private final Handler handler=new Handler(Looper.getMainLooper());
    private MediaProjection projection;
    private ImageReader reader;
    private VirtualDisplay display;
    private boolean finished;
    private int session;
    private long after;
    private final MediaProjection.Callback callback=new MediaProjection.Callback(){
        @Override public void onStop(){finish(null,"Screen sharing was stopped.");}
    };
    @Override public IBinder onBind(Intent i){return null;}
    @Override public int onStartCommand(Intent i,int flags,int id){
        if(i==null||finished||projection!=null){stopSelf();return START_NOT_STICKY;}
        session=i.getIntExtra("session",0);
        try {
            Notification.Builder notice=new Notification.Builder(this,"capture").setSmallIcon(R.drawable.ic_read)
                .setContentTitle("Selecting a screen area").setContentText("ReadSnap will stop sharing after one frame.").setOngoing(true);
            if(Build.VERSION.SDK_INT>=31)notice.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE);
            startForeground(62,notice.build(),ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION);
            Intent result=i.getParcelableExtra("data");
            MediaProjectionManager pm=getSystemService(MediaProjectionManager.class);
            projection=pm.getMediaProjection(Activity.RESULT_OK,result);
            if(projection==null)throw new SecurityException();
            projection.registerCallback(callback,handler);
            int w=i.getIntExtra("w",0),h=i.getIntExtra("h",0),dpi=getResources().getDisplayMetrics().densityDpi;
            double scale=Math.min(1.0,2560.0/Math.max(w,h));
            w=(int)Math.round(w*scale);h=(int)Math.round(h*scale);
            reader=ImageReader.newInstance(w,h,PixelFormat.RGBA_8888,3);
            reader.setOnImageAvailableListener(this::frame,handler);
            display=projection.createVirtualDisplay("ReadSnap selection",w,h,dpi,DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,reader.getSurface(),null,handler);
            handler.postDelayed(()->finish(null,"No frame received. Try a screenshot with Open image."),6500);
        } catch(Exception e){finish(null,"Couldn’t start sharing. Select area again or open an image.");}
        return START_NOT_STICKY;
    }
    private void frame(ImageReader r){
        if(finished)return;
        Bitmap b=null;
        try(Image img=r.acquireLatestImage()){
            if(img==null)return;
            Image.Plane p=img.getPlanes()[0];int w=img.getWidth(),h=img.getHeight();
            int stride=p.getRowStride();
            ByteBuffer data=p.getBuffer();
            if(p.getPixelStride()!=4)throw new IllegalStateException();
            b=Bitmap.createBitmap(w,h,Bitmap.Config.ARGB_8888);
            if(stride==w*4)b.copyPixelsFromBuffer(data);
            else{
                ByteBuffer tight=ByteBuffer.allocateDirect(w*h*4);
                for(int y=0;y<h;y++){
                    data.limit(y*stride+w*4);data.position(y*stride);tight.put(data);
                }
                tight.rewind();b.copyPixelsFromBuffer(tight);
            }
            int c=b.getPixel(w/2,h/2);boolean uniform=true;
            for(int y=1;y<12&&uniform;y++)for(int x=1;x<10;x++)if(b.getPixel(x*w/10,y*h/12)!=c){uniform=false;break;}
            if(uniform){
                if(after==0)after=SystemClock.elapsedRealtime()+950;
                if(SystemClock.elapsedRealtime()<after){b.recycle();return;}
            }
        }catch(Exception ex){finish(null,"This screen can’t be captured. Try a different page.");return;}
        finish(b,null);
    }
    private void cleanup(){
        handler.removeCallbacksAndMessages(null);
        if(display!=null){display.release();display=null;}
        if(reader!=null){reader.close();reader=null;}
        if(projection!=null){projection.unregisterCallback(callback);projection.stop();projection=null;}
    }
    private void finish(Bitmap b,String error){
        if(finished)return;finished=true;cleanup();stopForeground(STOP_FOREGROUND_REMOVE);stopSelf();
        CaptureActivity.deliver(session,b,error);
    }
    @Override public void onDestroy(){finished=true;cleanup();super.onDestroy();}
}

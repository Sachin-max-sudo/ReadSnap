package in.bolsnap.reader;

import android.app.*;
import android.content.*;
import android.content.res.Configuration;
import android.graphics.*;
import android.media.projection.*;
import android.net.Uri;
import android.os.*;
import android.util.DisplayMetrics;
import android.view.*;
import android.widget.*;
import java.lang.ref.WeakReference;
import java.util.concurrent.atomic.AtomicInteger;

public final class CaptureActivity extends Activity {
    static final AtomicInteger ids=new AtomicInteger();
    static WeakReference<CaptureActivity> active=new WeakReference<>(null);
    private final int session=ids.incrementAndGet();
    private Bitmap image;
    private boolean locked,fromFile,quick;
    private ReadSnap app;
    private Crop crop;
    private TextView hint,read;
    static Intent request(Context c){
        return new Intent(c,CaptureActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS|Intent.FLAG_ACTIVITY_NO_ANIMATION);
    }
    static boolean waiting(int key){
        CaptureActivity a=active.get();
        return a!=null&&a.quick&&a.session==key&&a.image==null&&!a.isFinishing()&&!a.isDestroyed()&&a.hasWindowFocus();
    }
    static void deliver(int key,Bitmap b,String error){
        CaptureActivity a=active.get();
        if(a==null||a.isFinishing()||a.isDestroyed()||a.session!=key||a.image!=null){if(b!=null)b.recycle();return;}
        if(b==null)a.fail(error);else a.showImage(b);
    }
    @Override protected void onCreate(Bundle state){
        super.onCreate(state);app=ReadSnap.of(this);app.stop();
        active=new WeakReference<>(this);
        if(state!=null){finish();return;}
        Uri uri=getIntent().getData();
        if(uri!=null){
            fromFile=true;
            if(!"content".equals(uri.getScheme())){fail("Choose an image from your device.");return;}
            app.background.execute(()->{
                try{
                    ImageDecoder.Source src=ImageDecoder.createSource(getContentResolver(),uri);
                    Bitmap b=ImageDecoder.decodeBitmap(src,(decoder,info,s)->{
                        decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                        int width=info.getSize().getWidth(),height=info.getSize().getHeight();
                        float scale=Math.min(1f,3000f/Math.max(width,height));
                        decoder.setTargetSize(Math.max(1,Math.round(width*scale)),Math.max(1,Math.round(height*scale)));
                    });
                    app.main.post(()->deliver(session,b,null));
                }catch(Exception|OutOfMemoryError ex){app.main.post(()->fail("Couldn’t open this image. Try a smaller PNG or JPEG."));}
            });
        }else if(Build.VERSION.SDK_INT>=30&&QuickCapture.ready()){
            quick=true;
            View decor=getWindow().getDecorView();
            decor.postDelayed(()->{
                if(waiting(session))QuickCapture.once(session);
                else if(!isFinishing()&&!isDestroyed()&&image==null)finishAndRemoveTask();
            },460);
            decor.postDelayed(()->{
                if(!isDestroyed()&&!isFinishing()&&image==null)fail("Quick capture timed out. Try again.");
            },4500);
        }else{
            MediaProjectionManager pm=getSystemService(MediaProjectionManager.class);
            try{
                Intent ask=Build.VERSION.SDK_INT>=34?pm.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay()):pm.createScreenCaptureIntent();
                startActivityForResult(ask,28);
            }catch(Exception ex){fail("Screen capture isn’t available. Share a screenshot with ReadSnap.");}
        }
    }
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code!=28)return;
        if(result!=RESULT_OK||data==null){finishAndRemoveTask();return;}
        int width,height;
        if(Build.VERSION.SDK_INT>=30){
            Rect bounds=getWindowManager().getMaximumWindowMetrics().getBounds();
            width=bounds.width();height=bounds.height();
        }else{
            DisplayMetrics metrics=new DisplayMetrics();getWindowManager().getDefaultDisplay().getRealMetrics(metrics);
            width=metrics.widthPixels;height=metrics.heightPixels;
        }
        Intent service=new Intent(this,FrameService.class).putExtra("session",session).putExtra("data",data).putExtra("w",width).putExtra("h",height);
        getWindow().getDecorView().postDelayed(()->{
            if(isFinishing()||isDestroyed())return;
            try{startForegroundService(service);}
            catch(Exception e){fail("Couldn’t capture. Try again from the Quick Settings tile.");}
        },310);
    }
    private int dp(float n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private void fail(String s){if(isFinishing()||isDestroyed())return;Toast.makeText(this,s,Toast.LENGTH_LONG).show();finishAndRemoveTask();}
    private TextView action(String label,int color){
        TextView t=new TextView(this);t.setText(label);t.setTextSize(15);t.setTextColor(color);t.setTypeface(Typeface.DEFAULT_BOLD);t.setGravity(Gravity.CENTER);
        t.setPadding(dp(16),dp(15),dp(16),dp(15));return t;
    }
    private void showImage(Bitmap b){
        image=b;
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        LinearLayout box=new LinearLayout(this);box.setOrientation(LinearLayout.VERTICAL);box.setBackgroundColor(0xff201d2d);
        box.setFitsSystemWindows(true);
        LinearLayout controls=new LinearLayout(this);controls.setGravity(Gravity.CENTER_VERTICAL);
        TextView close=action("Cancel",Color.WHITE);close.setOnClickListener(v->finishAndRemoveTask());
        controls.addView(close);hint=action("Circle or drag",0xfff4ece3);hint.setPadding(0,0,0,0);hint.setTextSize(14);
        controls.addView(hint,new LinearLayout.LayoutParams(0,-2,1));
        read=action("Read all",0xffffab7a);
        read.setOnClickListener(v->{
            if(crop.area.isEmpty())recognize(new Rect(0,0,b.getWidth(),b.getHeight()));
            else recognize(crop.selectedPixels());
        });
        controls.addView(read);box.addView(controls,new LinearLayout.LayoutParams(-1,-2));
        crop=new Crop();box.addView(crop,new LinearLayout.LayoutParams(-1,0,1));
        setContentView(box);
        if(app.option("speak"))app.warm();
    }
    private void recognize(Rect r){
        if(locked||image==null)return;
        if(!r.intersect(0,0,image.getWidth(),image.getHeight())||r.width()<6||r.height()<6){hint.setText("Drag a larger area");return;}
        locked=true;hint.setText("Reading…");
        Bitmap part=Bitmap.createBitmap(image,r.left,r.top,r.width(),r.height());
        Recognize.read(part,app.prefs.getInt("ocr",0),text->{
            if(part!=image)part.recycle();
            if(isFinishing()||isDestroyed())return;
            locked=false;
            if(text.isEmpty()){
                hint.setText("Try another area");
                Toast.makeText(this,"No readable text. Protected screens can appear blank.",Toast.LENGTH_SHORT).show();
                return;
            }
            app.set(text,true);
            if(fromFile||app.option("reader")||(!app.option("speak")&&!app.option("copy"))){
                startActivity(new Intent(this,MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP|Intent.FLAG_ACTIVITY_SINGLE_TOP));
            }else Toast.makeText(this,app.option("copy")?"Text copied":"Reading selection",Toast.LENGTH_SHORT).show();
            finishAndRemoveTask();
        });
    }
    @Override public void onConfigurationChanged(Configuration c){super.onConfigurationChanged(c);if(crop!=null)crop.reset();}
    @Override protected void onDestroy(){
        if(active.get()==this){active.clear();if(image==null&&!fromFile&&!quick)stopService(new Intent(this,FrameService.class));}
        super.onDestroy();
    }
    private final class Crop extends View {
        final RectF dest=new RectF(),area=new RectF();
        float scale;
        final Path trace=new Path();
        boolean drawing;
        void reset(){
            drawing=false;area.setEmpty();trace.reset();hint.setText("Circle or drag");
            read.setText("Read all");read.setEnabled(true);invalidate();
        }
        Rect selectedPixels(){
            return new Rect((int)((area.left-dest.left)/scale),(int)((area.top-dest.top)/scale),
                (int)Math.ceil((area.right-dest.left)/scale),(int)Math.ceil((area.bottom-dest.top)/scale));
        }
        final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);
        Crop(){super(CaptureActivity.this);setContentDescription("Circle text or drag a rectangle around it, then tap Read.");}
        @Override protected void onSizeChanged(int w,int h,int ow,int oh){
            scale=Math.min(w/(float)image.getWidth(),h/(float)image.getHeight());
            float dx=(w-image.getWidth()*scale)/2,dy=(h-image.getHeight()*scale)/2;
            dest.set(dx,dy,w-dx,h-dy);
        }
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);paint.setStyle(Paint.Style.FILL);paint.setColor(Color.WHITE);
            c.drawBitmap(image,null,dest,paint);
            if(!area.isEmpty()){
                c.save();c.clipOutRect(area);c.drawColor(0x860e0a18);c.restore();
                paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(dp(2));paint.setColor(0xffff9259);
                c.drawRoundRect(area,dp(5),dp(5),paint);
                if(drawing){
                    paint.setColor(0xfff77834);paint.setStrokeWidth(dp(3));paint.setStrokeCap(Paint.Cap.ROUND);
                    c.drawPath(trace,paint);
                }else{
                    paint.setStyle(Paint.Style.FILL);
                    for(float x:new float[]{area.left,area.right})for(float y:new float[]{area.top,area.bottom})
                        c.drawCircle(x,y,dp(4),paint);
                }
            }
        }
        // Use the bounds of the full stroke. A circle usually ends right where it began.
        void include(float x,float y,boolean first){
            x=Math.max(dest.left,Math.min(x,dest.right));
            y=Math.max(dest.top,Math.min(y,dest.bottom));
            if(first){
                area.set(x,y,x,y);trace.reset();trace.moveTo(x,y);
            }else{
                area.left=Math.min(area.left,x);area.right=Math.max(area.right,x);
                area.top=Math.min(area.top,y);area.bottom=Math.max(area.bottom,y);
                trace.lineTo(x,y);
            }
        }
        @Override public boolean onTouchEvent(MotionEvent e){
            if(locked||scale<=0)return true;
            switch(e.getActionMasked()){
              case MotionEvent.ACTION_DOWN:
                drawing=true;include(e.getX(),e.getY(),true);
                hint.setText("Select text");read.setEnabled(false);break;
              case MotionEvent.ACTION_MOVE:
              case MotionEvent.ACTION_UP:
                if(!drawing)break;
                for(int i=0;i<e.getHistorySize();i++)include(e.getHistoricalX(i),e.getHistoricalY(i),false);
                include(e.getX(),e.getY(),false);
                if(e.getActionMasked()==MotionEvent.ACTION_UP){
                    drawing=false;
                    if(area.width()<dp(6)||area.height()<dp(6)){
                        reset();hint.setText("Drag a larger area");
                    }else{
                        read.setText("✓ Read");read.setEnabled(true);hint.setText("Redraw or read");
                    }
                }
                break;
              case MotionEvent.ACTION_CANCEL:reset();break;
            }
            invalidate();return true;
        }
    }
}

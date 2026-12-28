package in.bolsnap.reader;

import android.app.*;
import android.content.*;
import android.os.*;
import android.widget.Toast;
import java.util.concurrent.*;
import java.io.*;
import com.k2fsa.sherpa.onnx.*;

public final class ReadSnap extends Application {
    static final String[] VOICES={"Rohan · India","Priyamvada · India","Lessac · US"};
    static final String[] MODELS={"rohan","priyamvada","lessac"};
    static final String[] MODES={"Automatic","Hindi","English"};
    final Handler main=new Handler(Looper.getMainLooper());
    final ExecutorService engine=Executors.newSingleThreadExecutor(), background=Executors.newSingleThreadExecutor();
    DeviceVoices device;
    SharedPreferences prefs;
    String text="",rawLines="",status="";
    Runnable update;
    Pronunciation pron;
    OfflineTts tts;
    String active="";
    String phase="Speak";
    int progress=0;
    static ReadSnap of(Context c){return (ReadSnap)c.getApplicationContext();}
    @Override public void onCreate(){
        super.onCreate();
        prefs=getSharedPreferences("options",MODE_PRIVATE);
        device=new DeviceVoices(this);
        NotificationManager nm=getSystemService(NotificationManager.class);
        nm.createNotificationChannel(new NotificationChannel("speech","Reading controls",NotificationManager.IMPORTANCE_LOW));
        nm.createNotificationChannel(new NotificationChannel("capture","Screen selection",NotificationManager.IMPORTANCE_LOW));
    }
    void pinShortcut(boolean enabled){
        NotificationManager nm=getSystemService(NotificationManager.class);
        if(!enabled){nm.cancel(65);prefs.edit().putBoolean("pin",false).apply();return;}
        if(!nm.areNotificationsEnabled()){
            Toast.makeText(this,"Allow notifications for the shortcut, or use Add tile.",Toast.LENGTH_LONG).show();
            return;
        }
        nm.createNotificationChannel(new NotificationChannel("shortcut","Read screen shortcut",NotificationManager.IMPORTANCE_LOW));
        PendingIntent tap=PendingIntent.getActivity(this,65,CaptureActivity.request(this),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n=new Notification.Builder(this,"shortcut").setSmallIcon(R.drawable.ic_read)
            .setContentTitle("Circle to read").setContentText("Tap to select text on this screen")
            .setVisibility(Notification.VISIBILITY_SECRET).setContentIntent(tap).setOngoing(true).setOnlyAlertOnce(true).build();
        nm.notify(65,n);prefs.edit().putBoolean("pin",true).apply();
    }
    boolean option(String name){return prefs.getBoolean(name,!"reader".equals(name)&&!"pin".equals(name));}
    int voice(){String id=prefs.getString("deviceVoice",null);return id==null?prefs.getInt("voice",0):device.selected(id);}
    void preview(){
        try{startForegroundService(new Intent(this,SpeechService.class).setAction("preview"));}
        catch(RuntimeException e){message("Preview unavailable.");}
    }
    float speed(){return prefs.getFloat("rate",1f);}
    void notifyUI(){if(update!=null)update.run();}
    void message(String s){status=s;notifyUI();}
    void set(String value,boolean ocr){
        stop();
        text=ocr&&!option("lines")?value.replace('\n',' '):value;
        rawLines=value;status="";
        if(ocr&&option("copy"))copy();
        notifyUI();
        if(option("speak"))play();
    }
    void copy(){
        if(text.isEmpty())return;
        ClipboardManager board=getSystemService(ClipboardManager.class);
        board.setPrimaryClip(ClipData.newPlainText("ReadSnap",text));
        message("Text copied");
    }
    void play(){
        if(text.trim().isEmpty())return;
        try {startForegroundService(new Intent(this,SpeechService.class).setAction("read"));}
        catch(Exception e){message("Open ReadSnap and tap Speak to start playback.");}
    }
    void stop(){if(SpeechService.current!=null)SpeechService.current.end();}
    void toggle(){if(SpeechService.current!=null&&!"Speak".equals(phase))SpeechService.current.toggle();else play();}
    void warm(){
        final int selected=voice();
        if(selected>=3)return;
        engine.execute(()->{try{prepare(selected);}catch(IOException e){main.post(()->message("Couldn’t open voice files. Check free storage and tap Speak."));}
            catch(RuntimeException|LinkageError e){main.post(()->message("Voice unavailable. Try a different voice."));}});
    }
    private void install(String name,File dest)throws IOException{
        if(dest.isFile()&&dest.length()>0)return;
        File parent=dest.getParentFile();
        if(parent==null||(!parent.isDirectory()&&!parent.mkdirs()))throw new IOException("Missing speech folder");
        File staged=new File(dest.getPath()+".tmp");
        try(InputStream in=getAssets().open(name);OutputStream out=new FileOutputStream(staged)){
            byte[] b=new byte[65536];int n;while((n=in.read(b))>0)out.write(b,0,n);
        }
        if(!staged.renameTo(dest))throw new IOException("Voice file could not be saved");
    }
    // Serialize initialization and synthesis. Keep one model in memory at a time.
    void prepare(int voice)throws IOException{
        String name=MODELS[voice];
        if(tts!=null&&active.equals(name))return;
        if(pron==null)pron=new Pronunciation(n->getAssets().open("voices/"+n));
        File root=new File(getNoBackupFilesDir(),"speech-1");
        if(!root.isDirectory()&&!root.mkdirs())throw new IOException();
        File marker=new File(root,"phonemes-ready");
        if(!marker.exists()){
            try(BufferedReader paths=new BufferedReader(new InputStreamReader(getAssets().open("voices/phoneme-files.txt"),java.nio.charset.StandardCharsets.UTF_8))){
                for(String path;(path=paths.readLine())!=null;)install("voices/"+path,new File(root,path));
            }
            marker.createNewFile();
        }
        install("voices/"+name+".onnx",new File(root,name+".onnx"));
        install("voices/"+name+".txt",new File(root,name+".txt"));
        if(tts!=null){tts.release();tts=null;active="";}
        OfflineTtsVitsModelConfig v=new OfflineTtsVitsModelConfig();
        v.setModel(new File(root,name+".onnx").getPath());
        v.setTokens(new File(root,name+".txt").getPath());
        v.setDataDir(new File(root,"espeak-ng-data").getPath());
        v.setNoiseScale(.46f);v.setNoiseScaleW(.25f);v.setLengthScale(1);
        OfflineTtsConfig cfg=new OfflineTtsConfig();
        cfg.getModel().setVits(v);cfg.getModel().setNumThreads(3);cfg.getModel().setProvider("cpu");
        cfg.setMaxNumSentences(1);cfg.setSilenceScale(.82f);
        tts=new OfflineTts(null,cfg);active=name;
    }
}

package in.bolsnap.reader;

import android.app.*;
import android.media.*;
import android.content.*;
import android.os.*;
import java.util.*;
import java.util.concurrent.*;
import com.k2fsa.sherpa.onnx.GeneratedAudio;

public final class SpeechService extends Service {
    static SpeechService current;
    private ReadSnap app;
    private AudioManager manager;
    private AudioFocusRequest focus;
    private volatile int token;
    private volatile boolean paused;
    private final ExecutorService playback=Executors.newSingleThreadExecutor();
    private volatile AudioTrack track;
    private final BroadcastReceiver noisy=new BroadcastReceiver(){
        @Override public void onReceive(Context c,Intent i){if(!paused)toggle();}
    };
    private final AudioAttributes attributes=new AudioAttributes.Builder().setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).setUsage(AudioAttributes.USAGE_MEDIA).build();
    @Override public IBinder onBind(Intent i){return null;}
    @Override public void onCreate(){
        super.onCreate();current=this;app=ReadSnap.of(this);manager=getSystemService(AudioManager.class);
        focus=new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK).setAudioAttributes(attributes)
            .setOnAudioFocusChangeListener(change->{if(change==AudioManager.AUDIOFOCUS_LOSS)end();else if(change<0&&!paused)toggle();}).build();
        if(Build.VERSION.SDK_INT>=33)registerReceiver(noisy,new IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY),RECEIVER_NOT_EXPORTED);
        else registerReceiver(noisy,new IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY));
    }
    private PendingIntent command(String name,int id){
        return PendingIntent.getService(this,id,new Intent(this,SpeechService.class).setAction(name),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT);
    }
    private Notification controls(){
        return new Notification.Builder(this,"speech").setContentTitle(paused?"Reading paused":"ReadSnap is reading")
            .setContentText("Tap to open the reader").setSmallIcon(R.drawable.ic_read).setOngoing(true).setOnlyAlertOnce(true)
            .setContentIntent(PendingIntent.getActivity(this,51,new Intent(this,MainActivity.class),PendingIntent.FLAG_IMMUTABLE))
            .addAction(new Notification.Action.Builder(null,paused?"Resume":"Pause",command("toggle",52)).build())
            .addAction(new Notification.Action.Builder(null,"Stop",command("stop",53)).build()).build();
    }
    @Override public int onStartCommand(Intent i,int flags,int id){
        if(i==null||"stop".equals(i.getAction())){end();return START_NOT_STICKY;}
        if("toggle".equals(i.getAction())){toggle();return START_NOT_STICKY;}
        current=this;int job=++token;paused=false;
        startForeground(64,controls());
        if(manager.requestAudioFocus(focus)!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED){app.message("Audio is in use. Tap Speak to try again.");end();return START_NOT_STICKY;}
        String text="preview".equals(i.getAction())?"Your meeting starts at ten. Kal subah please time par aana.":app.rawLines.isEmpty()?app.text:app.rawLines;
        String idVoice=app.prefs.getString("deviceVoice",null);int voice=app.voice();String own=app.prefs.getString("custom","");
        app.phase="Pause";app.progress=0;app.message("Preparing voice…");
        playback.execute(()->{
            try{speak(job,text,idVoice==null?voice:app.device.resolve(idVoice),own);}
            catch(Exception e){app.main.post(()->{if(token==job){app.message("Choose an available reading voice.");end();}});}
        });
        return START_NOT_STICKY;
    }
    void toggle(){
        if("Speak".equals(app.phase)){end();return;}
        if(paused&&manager.requestAudioFocus(focus)!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED)return;
        paused=!paused;
        AudioTrack t=track;
        try{if(t!=null){if(paused)t.pause();else t.play();}}catch(IllegalStateException ignored){}
        app.phase=paused?"Resume":"Pause";app.notifyUI();
        getSystemService(NotificationManager.class).notify(64,controls());
    }
    private Future<GeneratedAudio> synth(int job,int voice,String text){
        return app.engine.submit(()->job!=token?null:voice>=3?app.device.render(voice,text,app.speed()):app.tts.generate(text,0,app.speed()));
    }
    // AudioTrack sizes are byte counts, while the model returns samples per second.
    // Mono PCM16 has two bytes per frame, even for a 22,050 Hz voice.
    static int bufferBytes(int rate,int minimum){
        int frames=Math.max((rate+7)/8,Math.max(0,minimum));
        return frames*Short.BYTES;
    }
    static byte[] pcm16(float[] samples,int length){
        byte[] out=new byte[length*2];
        for(int i=0;i<length;i++){
            int value=Math.round(Math.min(1f,Math.max(-1f,samples[i]))*32767f);
            out[2*i]=(byte)value;
            out[2*i+1]=(byte)(value>>8);
        }
        return out;
    }
    static int writeBlock(AudioTrack track,byte[] samples,int at){
        return track.write(samples,at,Math.min(4096,samples.length-at),AudioTrack.WRITE_NON_BLOCKING);
    }
    AudioTrack openTrack(int rate){
        int min=AudioTrack.getMinBufferSize(rate,AudioFormat.CHANNEL_OUT_MONO,AudioFormat.ENCODING_PCM_16BIT);
        return new AudioTrack.Builder().setAudioAttributes(attributes)
            .setAudioFormat(new AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setSampleRate(rate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(bufferBytes(rate,min)).setTransferMode(AudioTrack.MODE_STREAM).build();
    }
    private void speak(int job,String text,int voice,String own){
        AudioTrack audio=null;
        String stage="Voice setup";
        try{
            List<String> lines=app.engine.submit(()->{
                if(job!=token)return Collections.<String>emptyList();
                if(voice>=3){
                    if(app.pron==null)app.pron=new Pronunciation(n->app.getAssets().open("voices/"+n));
                    return app.pron.phrases(text,app.device.hindi(voice),own);
                }
                app.prepare(voice);
                return app.pron.phrases(text,voice!=2,own);
            }).get();
            if(job!=token)return;
            if(lines.isEmpty())throw new IllegalArgumentException();
            stage="Speech synthesis";
            Future<GeneratedAudio> next=synth(job,voice,lines.get(0));
            long sent=0;
            for(int i=0;i<lines.size()&&token==job;i++){
                stage="Speech synthesis";
                GeneratedAudio g=next.get();
                if(job!=token||g==null)return;
                if(i+1<lines.size())next=synth(job,voice,lines.get(i+1));
                float[] pcm=g.getSamples();int rate=g.getSampleRate();
                if(pcm.length==0||rate<8000)continue;
                if(audio==null){
                    stage="Audio output";
                    audio=openTrack(rate);
                    track=audio;if(!paused)audio.play();
                }
                int size=pcm.length;
                while(size>0&&Math.abs(pcm[size-1])<.003)size--;
                size=Math.min(pcm.length,size+rate/6);
                byte[] samples=pcm16(pcm,size);
                stage="Audio playback";
                int at=0,last=-1;
                long lastWrite=SystemClock.elapsedRealtime();
                while(at<samples.length&&token==job){
                    if(paused){Thread.sleep(60);lastWrite=SystemClock.elapsedRealtime();continue;}
                    int n=writeBlock(audio,samples,at);
                    if(n<0)throw new IllegalStateException();
                    if(n==0){
                        if(SystemClock.elapsedRealtime()-lastWrite>5000)throw new TimeoutException();
                        Thread.sleep(12);continue;
                    }
                    lastWrite=SystemClock.elapsedRealtime();
                    at+=n;sent+=n/Short.BYTES;
                    int pct=(int)((i+at/(double)samples.length)*100/lines.size());
                    if(pct!=last){
                        last=pct;
                        app.main.post(()->{if(token==job){app.progress=pct;if("Preparing voice…".equals(app.status))app.status="";app.notifyUI();}});
                    }
                }
            }
            if(audio==null)throw new IllegalStateException("Empty speech");
            long drainedBy=SystemClock.elapsedRealtime()+5000;
            while(job==token&&(Integer.toUnsignedLong(audio.getPlaybackHeadPosition())<sent||paused)){
                if(paused)drainedBy=SystemClock.elapsedRealtime()+5000;
                else if(SystemClock.elapsedRealtime()>=drainedBy)throw new TimeoutException();
                Thread.sleep(30);
            }
            app.main.post(()->{if(job==token)end();});
        }catch(Exception|LinkageError e){
            Throwable reason=e instanceof ExecutionException&&e.getCause()!=null?e.getCause():e;
            String detail=stage+" failed ("+reason.getClass().getSimpleName()+").";
            app.main.post(()->{
                if(job!=token)return;
                app.message(detail);
                if(app.update==null)android.widget.Toast.makeText(app,detail,android.widget.Toast.LENGTH_LONG).show();
                end();
            });
        }finally{
            track=null;
            if(audio!=null){try{audio.pause();audio.flush();}catch(Exception ignored){}audio.release();}
        }
    }
    void end(){
        ++token;paused=false;app.phase="Speak";app.progress=0;
        if("Preparing voice…".equals(app.status))app.status="";
        app.notifyUI();manager.abandonAudioFocusRequest(focus);
        stopForeground(STOP_FOREGROUND_REMOVE);stopSelf();
    }
    @Override public void onDestroy(){
        ++token;if(current==this)current=null;playback.shutdownNow();manager.abandonAudioFocusRequest(focus);
        unregisterReceiver(noisy);super.onDestroy();
    }
}

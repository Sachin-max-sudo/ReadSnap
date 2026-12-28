package in.bolsnap.reader;

import android.speech.tts.*;
import android.os.Bundle;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import java.nio.*;
import com.k2fsa.sherpa.onnx.GeneratedAudio;

final class DeviceVoices {
    private final ReadSnap app;
    private TextToSpeech tts;
    private volatile List<Voice> list=Collections.emptyList();
    private final CountDownLatch ready=new CountDownLatch(1);
    private final ConcurrentMap<String,CompletableFuture<Boolean>> pending=new ConcurrentHashMap<>();
    DeviceVoices(ReadSnap a){
        app=a;
        try{tts=new TextToSpeech(a,status->a.main.post(()->init(status)));}
        catch(RuntimeException e){ready.countDown();}
    }
    void init(int status){
        try{
            if(status!=TextToSpeech.SUCCESS)return;
            tts.setOnUtteranceProgressListener(new UtteranceProgressListener(){
                public void onStart(String id){}
                public void onDone(String id){finish(id,true);}
                public void onError(String id){finish(id,false);}
                void finish(String id,boolean ok){CompletableFuture<Boolean> f=pending.get(id);if(f!=null)f.complete(ok);}
            });
            ArrayList<Voice> found=new ArrayList<>();
            for(Voice v:tts.getVoices()){
                Locale l=v.getLocale();
                if(!v.isNetworkConnectionRequired() && !v.getFeatures().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
                    && "IN".equals(l.getCountry()) && ("en".equals(l.getLanguage())||"hi".equals(l.getLanguage())))found.add(v);
            }
            found.sort(Comparator.comparing(Voice::getName));
            list=found;
        }catch(RuntimeException ignored){}finally{ready.countDown();app.notifyUI();}
    }
    String name(int n){return list.get(n-3).getName();}
    int selected(String id){
        for(int i=0;i<list.size();i++)if(list.get(i).getName().equals(id))return i+3;
        return 0;
    }
    String[] labels(){
        ArrayList<String> all=new ArrayList<>(Arrays.asList(ReadSnap.VOICES));
        for(Voice v:list)all.add((v.getLocale().getLanguage().equals("hi")?"Hindi":"Indian English")+" · "+v.getName());
        return all.toArray(new String[0]);
    }
    boolean hindi(int n){return "hi".equals(list.get(n-3).getLocale().getLanguage());}
    int resolve(String id)throws Exception{
        if(!ready.await(6,TimeUnit.SECONDS)||selected(id)<3)throw new IOException("Voice missing");
        return selected(id);
    }
    GeneratedAudio render(int index,String text,float speed)throws Exception{
        Voice v=list.get(index-3);
        if(tts.setVoice(v)!=TextToSpeech.SUCCESS || !v.equals(tts.getVoice()))throw new IOException("Voice unavailable");
        tts.setSpeechRate(speed);
        File file=File.createTempFile("preview-",".wav",app.getCacheDir());
        String id=UUID.randomUUID().toString();
        CompletableFuture<Boolean> f=new CompletableFuture<>();
        pending.put(id,f);
        try{
            if(tts.synthesizeToFile(text,new Bundle(),file,id)!=TextToSpeech.SUCCESS||!f.get(15,TimeUnit.SECONDS))throw new IOException("Speech failed");
            if(file.length()>16000000)throw new IOException();
            return decode(java.nio.file.Files.readAllBytes(file.toPath()));
        }finally{pending.remove(id);file.delete();}
    }
    static GeneratedAudio decode(byte[] data)throws IOException{
        ByteBuffer b=ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN);
        if(data.length<44||b.getInt(0)!=0x46464952||b.getInt(8)!=0x45564157)throw new IOException();
        int rate=0,channels=0;
        for(int at=12;at<=data.length-8;){
            int type=b.getInt(at),n=b.getInt(at+4);at+=8;
            if(n<0||n>data.length-at)throw new IOException();
            if(type==0x20746d66 && n>=16){
                if(b.getShort(at)!=1||b.getShort(at+14)!=16)throw new IOException();
                channels=b.getShort(at+2);rate=b.getInt(at+4);
            }else if(type==0x61746164 && rate>=8000 && (channels==1||channels==2)){
                float[] samples=new float[n/(2*channels)];
                for(int i=0;i<samples.length;i++)samples[i]=b.getShort(at+i*2*channels)/32768f;
                return new GeneratedAudio(samples,rate);
            }
            at+=n+(n&1);
        }
        throw new IOException();
    }
}

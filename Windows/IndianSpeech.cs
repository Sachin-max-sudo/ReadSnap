using System.Runtime.InteropServices;
namespace ReadSnap;

sealed record IndianSpeech(string Id,string Name,bool Hindi) {
    static dynamic New(string name)=>Activator.CreateInstance(Type.GetTypeFromProgID("SAPI."+name,true)!)!;
    static void Release(object? o){if(o!=null && Marshal.IsComObject(o))Marshal.FinalReleaseComObject(o);}
    public static List<IndianSpeech> Installed(){
        List<IndianSpeech> result=[];
        dynamic? voice=null;
        try {
            voice=New("SpVoice");
            foreach(var code in new[]{"4009","439"}){
                dynamic tokens=voice.GetVoices("Language="+code,"");
                try {
                    for(int i=0;i<tokens.Count;i++){
                        dynamic t=tokens.Item(i);
                        try{result.Add(new IndianSpeech(t.Id,t.GetDescription(0),code=="439"));}
                        finally{Release(t);}
                    }
                } finally{Release(tokens);}
            }
        } catch(Exception){ /* SAPI may be unavailable on this installation. */ }
        finally{Release(voice);}
        return result;
    }
    public (short[],int) Render(string text,float speed){
        dynamic? voice=null,stream=null,token=null,format=null;
        try{
            voice=New("SpVoice");
            dynamic tokens=voice.GetVoices(Hindi?"Language=439":"Language=4009","");
            try{
                for(int i=0;i<tokens.Count;i++){
                    dynamic candidate=tokens.Item(i);
                    if((string)candidate.Id==Id){token=candidate;break;}
                    Release(candidate);
                }
            }finally{Release(tokens);}
            if(token==null)throw new InvalidOperationException("Voice unavailable. Choose another voice.");
            voice.Voice=token;
            stream=New("SpMemoryStream");format=New("SpAudioFormat");
            format.Type=22; // SAFT22kHz16BitMono
            stream.Format=format;
            voice.AllowAudioOutputFormatChangesOnNextSet=false;
            voice.AudioOutputStream=stream;
            voice.Rate=(int)Math.Round(Math.Log2(speed)*5);
            voice.Speak(text,16); // SPF_IS_NOT_XML
            byte[] bytes=(byte[])stream.GetData();
            short[] samples=new short[bytes.Length/2];
            Buffer.BlockCopy(bytes,0,samples,0,samples.Length*2);
            return(samples,22050);
        } finally{Release(voice);Release(stream);Release(format);Release(token);}
    }
}

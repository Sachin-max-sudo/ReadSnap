using System.Runtime.InteropServices;
namespace ReadSnap;

sealed class VoiceEngine : IDisposable {
    public void Dispose(){lock(sync){if(handle!=0)SherpaOnnxDestroyOfflineTts(handle);handle=0;}}
    const string Lib="sherpa-onnx-c-api";
    // 64-bit sherpa-onnx 1.13.8 C ABI. Unused model configurations are zeroed.
    [StructLayout(LayoutKind.Explicit,Size=448)]
    struct Config {
        [FieldOffset(0)] public nint model;
        [FieldOffset(16)] public nint tokens;
        [FieldOffset(24)] public nint data;
        [FieldOffset(32)] public float noise;
        [FieldOffset(36)] public float noiseW;
        [FieldOffset(40)] public float length;
        [FieldOffset(56)] public int threads;
        [FieldOffset(424)] public int sentences;
        [FieldOffset(440)] public float silence;
    }
    [StructLayout(LayoutKind.Explicit,Size=56)]
    struct Generation {
        [FieldOffset(0)] public float silence;
        [FieldOffset(4)] public float speed;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Wave { public nint samples;public int count,rate; }
    [DllImport(Lib)] static extern nint SherpaOnnxCreateOfflineTts(ref Config cfg);
    [DllImport(Lib)] static extern void SherpaOnnxDestroyOfflineTts(nint tts);
    [DllImport(Lib)] static extern nint SherpaOnnxOfflineTtsGenerateWithConfig(nint tts,[MarshalAs(UnmanagedType.LPUTF8Str)] string text,ref Generation g,nint callback,nint arg);
    [DllImport(Lib)] static extern void SherpaOnnxDestroyOfflineTtsGeneratedAudio(nint audio);
    nint handle;
    int current=-1;
    static readonly string[] Models=["rohan","priyamvada","lessac"];
    internal readonly Lazy<Pronunciation> Dictionary=new(()=>new("Data/Voices"));
    readonly object sync=new();
    public void Prepare(int index){
        lock(sync){
            if(current==index&&handle!=0)return;
            if(handle!=0){SherpaOnnxDestroyOfflineTts(handle);handle=0;}
            var model="Data/Voices/"+Models[index];
            Config cfg=new(){
                model=Marshal.StringToCoTaskMemUTF8(model+".onnx"),
                tokens=Marshal.StringToCoTaskMemUTF8(model+".txt"),
                data=Marshal.StringToCoTaskMemUTF8("Data/Voices/espeak-ng-data"),
                noise=.46f,noiseW=.25f,length=1f,threads=3,sentences=1,silence=.8f
            };
            try{handle=SherpaOnnxCreateOfflineTts(ref cfg);}
            finally{Marshal.FreeCoTaskMem(cfg.model);Marshal.FreeCoTaskMem(cfg.tokens);Marshal.FreeCoTaskMem(cfg.data);}
            if(handle==0)throw new InvalidOperationException("Could not load "+Models[index]+" voice.");
            current=index;
        }
    }
    public (short[] samples,int rate) Speak(string text,int index,float speed,CancellationToken token){
        lock(sync){
            token.ThrowIfCancellationRequested();
            Prepare(index);
            var g=new Generation{speed=speed,silence=.82f};
            nint ptr=SherpaOnnxOfflineTtsGenerateWithConfig(handle,text,ref g,0,0);
            if(ptr==0)throw new InvalidOperationException("Voice could not read this selection.");
            try{
                token.ThrowIfCancellationRequested();
                var w=Marshal.PtrToStructure<Wave>(ptr);
                if(w.rate<8000||w.count<1||w.count>22050000||w.samples==0)return ([],0);
                var f=new float[w.count];
                Marshal.Copy(w.samples,f,0,w.count);
                int n=f.Length;
                while(n>0&&Math.Abs(f[n-1])<.003f)n--;
                if(n==0)return ([],0);
                n=Math.Min(w.count,n+w.rate/6);
                var pcm=new short[n];
                for(int i=0;i<n;i++)pcm[i]=(short)Math.Clamp(f[i]*31600f,-32767f,32767f);
                return(pcm,w.rate);
            }finally{SherpaOnnxDestroyOfflineTtsGeneratedAudio(ptr);}
        }
    }
}

sealed class OcrEngine : IDisposable {
    public void Dispose(){lock(sync){if(handle!=0)TessBaseAPIDelete(handle);handle=0;}}
    const string Lib="tesseract50";
    [DllImport(Lib)]static extern nint TessBaseAPICreate();
    [DllImport(Lib)]static extern void TessBaseAPIDelete(nint api);
    [DllImport(Lib)]static extern int TessBaseAPIInit3(nint api,string path,string languages);
    [DllImport(Lib)]static extern void TessBaseAPISetImage(nint api,byte[] pixels,int width,int height,int bpp,int stride);
    [DllImport(Lib)]static extern void TessBaseAPISetSourceResolution(nint api,int dpi);
    [DllImport(Lib)]static extern void TessBaseAPISetPageSegMode(nint api,int mode);
    [DllImport(Lib)]static extern nint TessBaseAPIGetUTF8Text(nint api);
    [DllImport(Lib)]static extern void TessDeleteText(nint text);
    [DllImport(Lib)]static extern void TessBaseAPIClear(nint api);
    readonly object sync=new();
    nint handle;
    int current=-1;
    public void Prepare(int language){
        lock(sync){
            if(handle!=0&&current==language)return;
            if(handle!=0)TessBaseAPIDelete(handle);
            handle=TessBaseAPICreate();
            string lang=language==1?"hin":language==2?"eng":"eng+hin";
            if(handle==0||TessBaseAPIInit3(handle,"Data/tessdata",lang)!=0){
                if(handle!=0)TessBaseAPIDelete(handle);
                handle=0; throw new InvalidOperationException("OCR language files could not be opened.");
            }
            current=language;
        }
    }
    public string Read(byte[] gray,int w,int h,int language){
        if(w<=0||h<=0||gray.Length!=checked(w*h))throw new ArgumentException("Invalid picture.");
        lock(sync){
            Prepare(language);
            TessBaseAPISetImage(handle,gray,w,h,1,w);
            TessBaseAPISetSourceResolution(handle,230);
            nint str=0;
            try{
                foreach(int mode in h>650?new[]{3,6}:new[]{6,11}){
                    TessBaseAPISetPageSegMode(handle,mode);
                    str=TessBaseAPIGetUTF8Text(handle);
                    string txt=str==0?"":Marshal.PtrToStringUTF8(str)!.Trim();
                    if(txt.Length>0)return txt;
                    if(str!=0){TessDeleteText(str);str=0;}
                }
                return "";
            }finally{if(str!=0)TessDeleteText(str);TessBaseAPIClear(handle);}
        }
    }
}

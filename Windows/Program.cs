using System.Reflection;
using System.Runtime.InteropServices;
using System.Text.Json;
namespace ReadSnap;
internal static class Program {
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    static extern nint LoadLibraryExW(string file,nint reserved,uint flags);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern uint RegisterWindowMessageW(string name);
    [DllImport("user32.dll")] static extern bool PostMessageW(nint window,uint msg,nint w,nint l);
    internal static readonly uint Wake=RegisterWindowMessageW("ReadSnap.Reader.Reopen.1");
    [STAThread] static void Main(){
        ApplicationConfiguration.Initialize();
        using var instance=new Mutex(true,@"Local\ReadSnap.Reader.1",out bool first);
        if(!first){PostMessageW(0xffff,Wake,0,0);return;}
        try{
            // IncludeAllContentForSelfExtract places the assembly and its private content together.
#pragma warning disable IL3000
            string? root=Path.GetDirectoryName(typeof(Program).Assembly.Location);
#pragma warning restore IL3000
            if(string.IsNullOrEmpty(root)||!Directory.Exists(Path.Combine(root,"Data")))root=AppContext.BaseDirectory;
            Directory.SetCurrentDirectory(root);
            if(!File.Exists("Data/Voices/rohan.onnx"))throw new IOException("The offline data folder is missing. Open the complete ReadSnap build.");
            NativeLibrary.SetDllImportResolver(typeof(Program).Assembly,(lib,_,_)=>{
                if(lib is not ("sherpa-onnx-c-api" or "tesseract50"))return 0;
                string file=Path.Combine(root,"Data","Native",lib+".dll");
                var h=LoadLibraryExW(file,0,0x100|0x800);
                if(h==0)throw new DllNotFoundException($"Could not load {lib}. Windows error {Marshal.GetLastWin32Error()}.");
                return h;
            });
            Environment.SetEnvironmentVariable("OMP_THREAD_LIMIT","3");
            Environment.SetEnvironmentVariable("TESSDATA_PREFIX",null);
            using var reader=new Reader();
            Application.Run(reader);
        }catch(Exception e){MessageBox.Show(e.Message,"ReadSnap",MessageBoxButtons.OK,MessageBoxIcon.Error);}
    }
}
sealed class Options {
    public string? SystemVoice{get;set;}
    public int Voice{get;set;}
    public float Speed{get;set;}=1;
    public int Language{get;set;}
    public bool Copy{get;set;}=true;
    public bool Speak{get;set;}=true;
    public bool ShowReader{get;set;}
    public bool Lines{get;set;}=true;
    public string Corrections{get;set;}="";
    public int Shortcut{get;set;}
    static string PathName=>Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"BolSnap","options.json");
    public static Options Load(){
        try{
            var o=JsonSerializer.Deserialize<Options>(File.ReadAllText(PathName))??new();
            o.Voice=Math.Clamp(o.Voice,0,2);o.Shortcut=Math.Clamp(o.Shortcut,0,2);o.Language=Math.Clamp(o.Language,0,2);o.Corrections??="";
            return o;
        }catch{return new();}
    }
    public void Save(){
        try{
            Directory.CreateDirectory(Path.GetDirectoryName(PathName)!);
            File.WriteAllText(PathName+".new",JsonSerializer.Serialize(this));
            File.Move(PathName+".new",PathName,true);
        }catch(IOException){}catch(UnauthorizedAccessException){}
    }
}

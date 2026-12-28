using System.Runtime.InteropServices;
namespace ReadSnap;

// One waveOut device for a whole reading, with the next phrase synthesized during playback.
sealed class Playback : IDisposable {
    [StructLayout(LayoutKind.Sequential,Pack=2)]
    struct Format {public ushort pcm,channels; public uint rate,bytes; public ushort align,bits,extra;}
    [StructLayout(LayoutKind.Sequential)]
    struct Header {public nint data;public uint bytes,recorded;public nuint user;public uint flags,loops;public nint next,reserved;}
    const string Lib="winmm.dll";
    [DllImport(Lib)]static extern int waveOutOpen(out nint device,uint id,ref Format fmt,nint callback,nint arg,uint flags);
    [DllImport(Lib)]static extern int waveOutPrepareHeader(nint device,nint hdr,int cb);
    [DllImport(Lib)]static extern int waveOutWrite(nint device,nint hdr,int cb);
    [DllImport(Lib)]static extern int waveOutUnprepareHeader(nint device,nint hdr,int cb);
    [DllImport(Lib)]static extern int waveOutPause(nint device);
    [DllImport(Lib)]static extern int waveOutRestart(nint device);
    [DllImport(Lib)]static extern int waveOutReset(nint device);
    [DllImport(Lib)]static extern int waveOutClose(nint device);
    nint device;
    readonly object sync=new();
    public bool Paused {get;private set;}
    public void Pause(){
        lock(sync){
            Paused=!Paused;
            if(device!=0){if(Paused)waveOutPause(device);else waveOutRestart(device);}
        }
    }
    static void Check(int n){if(n!=0)throw new InvalidOperationException("Check the Windows sound output device. Audio error "+n+".");}
    public void Play(short[] samples,int rate,CancellationToken token){
        if(samples.Length==0)return;
        token.ThrowIfCancellationRequested();
        lock(sync){
            if(device==0){
                Format fmt=new(){pcm=1,channels=1,rate=(uint)rate,bytes=(uint)rate*2,align=2,bits=16};
                Check(waveOutOpen(out var d,uint.MaxValue,ref fmt,0,0,0));device=d;
                if(Paused)waveOutPause(device);
            }
        }
        int cb=Marshal.SizeOf<Header>();
        nint hdr=Marshal.AllocHGlobal(cb);
        var pin=GCHandle.Alloc(samples,GCHandleType.Pinned);
        bool prepared=false;
        try{
            var h=new Header{data=pin.AddrOfPinnedObject(),bytes=(uint)samples.Length*2};
            Marshal.StructureToPtr(h,hdr,false);
            Check(waveOutPrepareHeader(device,hdr,cb));prepared=true;
            token.ThrowIfCancellationRequested();
            Check(waveOutWrite(device,hdr,cb));
            int timeLeft=8000+(int)(samples.Length*1000L/rate);
            int offset=Marshal.OffsetOf<Header>(nameof(Header.flags)).ToInt32();
            while((Marshal.ReadInt32(hdr,offset)&1)==0){
                token.ThrowIfCancellationRequested();
                Thread.Sleep(12);
                lock(sync){if(!Paused&&(timeLeft-=12)<0)throw new TimeoutException("Audio device stopped responding.");}
            }
        }finally{
            if(prepared){
                lock(sync){
                    if((Marshal.ReadInt32(hdr,Marshal.OffsetOf<Header>(nameof(Header.flags)).ToInt32())&1)==0)waveOutReset(device);
                    while(waveOutUnprepareHeader(device,hdr,cb)==33)Thread.Sleep(5);
                }
            }
            pin.Free();Marshal.FreeHGlobal(hdr);
        }
    }
    public void Dispose(){lock(sync){if(device!=0){waveOutReset(device);waveOutClose(device);device=0;}}}
}

using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using static ReadSnap.Skin;

namespace ReadSnap;
sealed partial class Reader:Form {
    readonly List<IndianSpeech> installed=IndianSpeech.Installed();
    IndianSpeech? LocalVoice=>speaker.SelectedIndex>=3?installed[speaker.SelectedIndex-3]:null;
    bool previewing;
    readonly Options opts=Options.Load();
    readonly VoiceEngine voice=new();
    readonly OcrEngine ocr=new();
    readonly TextBox editor=new();
    readonly Label note=new(),words=new(),keys=new();
    readonly ComboBox speaker=new(),rate=new();
    readonly ProgressBar progress=new();
    readonly NotifyIcon tray=new();
    readonly ContextMenuStrip menu=new();
    readonly ActionButton play,stop,select;
    readonly Banner hero=new();
    readonly Panel card=new();
    readonly float[] speeds=[.7f,.8f,.9f,1f,1.1f,1.2f,1.3f,1.5f,1.8f,2f];
    readonly string[] shortcuts=["Ctrl + Shift + 2","Ctrl + Shift + 3","Ctrl + Alt + Q"];
    CancellationTokenSource? job;
    Playback? output;
    bool programEdit,exiting,selecting;
    int request;
    string raw="";
    volatile float speed;
    T Put<T>(Control parent,T c,int x,int y,int w,int h,AnchorStyles sides=AnchorStyles.Top|AnchorStyles.Left) where T:Control{
        c.Bounds=new Rectangle(x,y,w,h);c.Anchor=sides;parent.Controls.Add(c);return c;
    }
    Label LabelAt(Control parent,string text,int x,int y,int w,int h,float sz=10,bool bold=false){
        return Put(parent,new Label{AutoSize=false,Text=text,TextAlign=ContentAlignment.MiddleLeft,ForeColor=Ink,Font=Type(sz,bold),UseMnemonic=false},x,y,w,h);
    }
    const AnchorStyles BottomLeft=AnchorStyles.Bottom|AnchorStyles.Left,BottomRight=AnchorStyles.Bottom|AnchorStyles.Right,
        Across=AnchorStyles.Top|AnchorStyles.Left|AnchorStyles.Right,All=Across|AnchorStyles.Bottom,RightTop=AnchorStyles.Top|AnchorStyles.Right;
    public Reader(){
        SuspendLayout();
        Text="ReadSnap";Icon=new Icon("ReadSnap.ico");Font=Type(10);ForeColor=Ink;BackColor=Paper;
        StartPosition=FormStartPosition.CenterScreen;AutoScaleMode=AutoScaleMode.Dpi;AutoScaleDimensions=new SizeF(96,96);
        ClientSize=new Size(564,604);MinimumSize=new Size(565,522);
        Put(this,new PictureBox{Image=new Icon("ReadSnap.ico",64,64).ToBitmap(),SizeMode=PictureBoxSizeMode.Zoom},17,12,44,44);
        LabelAt(this,"ReadSnap",66,12,185,44,18,true);
        Put(this,new ActionButton("Open image",Paper,Ink,(_,_)=>OpenImage()),313,14,122,40,RightTop);
        Put(this,new ActionButton("Settings",Soft,Ink,(_,_)=>Settings()),443,14,101,40,RightTop);
        Put(this,hero,20,66,524,138,Across);
        select=Put(hero,new ActionButton("Select area",Accent,Ink,(_,_)=>CaptureScreen()),22,68,141,46);
        keys.TextAlign=ContentAlignment.MiddleLeft;keys.BackColor=Color.Transparent;keys.ForeColor=Color.White;keys.Font=Type(10,true);
        Put(hero,keys,174,68,162,46);
        var auto=Put(this,new CheckBox{Text="Auto-speak",Checked=opts.Speak,Cursor=Cursors.Hand},27,211,130,36);
        var copy=Put(this,new CheckBox{Text="Auto-copy",Checked=opts.Copy,Cursor=Cursors.Hand},163,211,125,36);
        auto.CheckedChanged+=(_,_)=>{opts.Speak=auto.Checked;opts.Save();};
        copy.CheckedChanged+=(_,_)=>{opts.Copy=copy.Checked;opts.Save();};
        LabelAt(this,"Ctrl + Alt + S   Stop",368,211,170,36,9).Anchor=RightTop;
        card.BackColor=Color.White;
        Put(this,card,20,252,524,276,All);
        LabelAt(card,"Reader",14,7,110,37,13,true);
        Put(card,new ActionButton("Paste",Color.White,Green,(_,_)=>Paste()),278,7,80,36,RightTop);
        Put(card,new ActionButton("Copy",Color.White,Ink,(_,_)=>Copy()),358,7,75,36,RightTop);
        Put(card,new ActionButton("Clear",Color.White,Muted,(_,_)=>{editor.Clear();Status("Ready");}),433,7,78,36,RightTop);
        Put(card,new Panel{BackColor=Border},0,49,524,1,Across);
        editor.BorderStyle=BorderStyle.None;editor.Multiline=true;editor.AcceptsReturn=true;
        editor.ScrollBars=ScrollBars.Vertical;editor.Font=Type(12);editor.ForeColor=Ink;
        editor.PlaceholderText="Select an area, paste text or open an image.\r\nHindi, English and Hinglish are supported.";
        Put(card,editor,17,64,495,142,All);
        words.Font=Type(9);words.ForeColor=Muted;words.TextAlign=ContentAlignment.MiddleLeft;
        Put(card,words,15,226,96,39,BottomLeft);
        note.Font=Type(9);note.ForeColor=Green;note.TextAlign=ContentAlignment.MiddleRight;note.AutoEllipsis=true;note.UseMnemonic=false;
        Put(card,note,112,226,396,39,BottomLeft|AnchorStyles.Right);
        Put(card,progress,0,272,524,4,BottomLeft|AnchorStyles.Right);
        play=Put(this,new ActionButton("Speak",Ink,Color.White,(_,_)=>Toggle()),20,541,115,45,BottomLeft);
        stop=Put(this,new ActionButton("Stop",Soft,Ink,(_,_)=>Stop()),142,541,83,45,BottomLeft);
        speaker.DropDownStyle=rate.DropDownStyle=ComboBoxStyle.DropDownList;
        speaker.Items.AddRange(["Rohan · India","Priyamvada · India","Lessac · US"]);
        foreach(var v in installed)speaker.Items.Add(v.Name);
        speaker.DropDownWidth=360;
        int local=installed.FindIndex(v=>v.Id==opts.SystemVoice);
        speaker.SelectedIndex=local<0?opts.Voice:3+local;
        Put(this,new ActionButton("Preview",Soft,Ink,(_,_)=>Start(true)),211,14,97,40,RightTop);
        Put(this,speaker,238,550,201,35,BottomRight);
        foreach(var v in speeds)rate.Items.Add(v.ToString("0.0")+"×");
        rate.SelectedIndex=Array.IndexOf(speeds,opts.Speed);
        if(rate.SelectedIndex<0)rate.SelectedIndex=3;
        speed=speeds[rate.SelectedIndex];
        Put(this,rate,447,550,97,35,BottomRight);
        rate.SelectedIndexChanged+=(_,_)=>{speed=opts.Speed=speeds[rate.SelectedIndex];opts.Save();if(job!=null)Status("New speed applies to upcoming phrases");};
        speaker.SelectedIndexChanged+=(_,_)=>{
            bool reading=job!=null&&!previewing;Stop();opts.SystemVoice=LocalVoice?.Id;if(LocalVoice==null)opts.Voice=speaker.SelectedIndex;opts.Save();
            if(reading)Start();else Warm();
        };
        editor.TextChanged+=(_,_)=>{
            if(!programEdit){request++;raw=editor.Text;Stop();Status("Ready");}
            int n=Regex.Count(editor.Text,@"\S+");words.Text=n+(n==1?" word":" words");Buttons();
        };
        menu.Items.Add("Open reader",null,(_,_)=>Reveal());
        menu.Items.Add("Select area",null,(_,_)=>CaptureScreen());
        menu.Items.Add("Speak / Pause / Resume",null,(_,_)=>Toggle());
        menu.Items.Add("Stop reading",null,(_,_)=>Stop());
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("Exit ReadSnap",null,(_,_)=>{exiting=true;Close();});
        tray.Icon=Icon;tray.Text="ReadSnap";tray.ContextMenuStrip=menu;
        tray.DoubleClick+=(_,_)=>Reveal();
        ResumeLayout(true);
        words.Text="0 words";Status("Ready");Buttons();
        Shown+=(_,_)=>{
            tray.Visible=true;RegisterKeys();Warm();
            var space=Screen.FromControl(this).WorkingArea;
            if(Height>space.Height){MinimumSize=new Size(MinimumSize.Width,Math.Min(MinimumSize.Height,space.Height));Height=space.Height;Top=space.Top;}
        };
        FormClosing+=(_,e)=>{
            if(!exiting&&e.CloseReason==CloseReason.UserClosing){
                e.Cancel=true;Hide();Notify("Still running in the tray. "+keys.Text+" selects text. Right-click the icon to exit.");return;
            }
            exiting=true;request++;Stop();tray.Visible=false;tray.Dispose();menu.Dispose();UnregisterKeys();
        };
        FormClosed+=(_,_)=>{voice.Dispose();ocr.Dispose();};
    }
    void Reveal(){if(!Visible)Show();WindowState=FormWindowState.Normal;Activate();editor.Focus();}
    void Warm(){
        if(LocalVoice!=null)return;
        int index=opts.Voice,lang=opts.Language;
        _=Task.Run(()=>{try{_=voice.Dictionary.Value;voice.Prepare(index);}catch{/* Retried on Speak. */}});
        _=Task.Run(()=>{try{ocr.Prepare(lang);}catch{/* Retried on capture. */}});
    }
    void Notify(string s){if(!exiting&&tray.Visible)tray.ShowBalloonTip(2200,"ReadSnap",s,ToolTipIcon.Info);}
    void Status(string s,bool alert=false){
        note.ForeColor=alert?Color.FromArgb(161,57,40):Green;note.Text=s;
        if(alert&&(!Visible||WindowState==FormWindowState.Minimized||!ContainsFocus))Notify(s);
    }
    void Buttons(){
        play.Text=job==null?"Speak":output?.Paused==true?"Resume":"Pause";
        play.Enabled=job!=null||!string.IsNullOrWhiteSpace(editor.Text);stop.Enabled=job!=null;
    }
    void Stop(){
        job?.Cancel();job=null;output=null;progress.Value=0;Status("Ready");Buttons();
    }
    void Toggle(){
        if(job==null){Start();return;}
        output?.Pause();Buttons();Status(output?.Paused==true?"Paused":"Reading…");
    }
    async void Start(bool preview=false){
        if(!preview&&string.IsNullOrWhiteSpace(raw))return;
        Stop();
        using var cancel=new CancellationTokenSource();var ct=cancel.Token;
        using var player=new Playback();output=player;job=cancel;
        previewing=preview;var native=LocalVoice;
        var text=preview?"Your meeting starts at ten. Kal subah please time par aana.":raw;var index=opts.Voice;var corrections=opts.Corrections;
        Status("Preparing voice…");Buttons();
        try{
            var parts=await Task.Run(()=>voice.Dictionary.Value.Split(text,native?.Hindi ?? (index!=2),corrections),ct);
            ct.ThrowIfCancellationRequested();
            if(parts.Count==0)throw new InvalidOperationException("Select some readable words.");
            Task<(short[] samples,int rate)> Render(int i)=>Task.Run(()=>native?.Render(parts[i],speed) ?? voice.Speak(parts[i],index,speed,ct),ct);
            var next=Render(0);bool any=false;
            for(int i=0;i<parts.Count;i++){
                var audio=await next;
                ct.ThrowIfCancellationRequested();
                if(i+1<parts.Count)next=Render(i+1);
                if(audio.samples.Length==0)continue;
                any=true;Status(player.Paused?"Paused":$"Reading {i+1} of {parts.Count}");
                await Task.Run(()=>player.Play(audio.samples,audio.rate,ct),ct);
                ct.ThrowIfCancellationRequested();
                progress.Value=(i+1)*100/parts.Count;
            }
            if(!any)throw new InvalidOperationException("Try another voice for this text.");
            Status("Finished");
        }catch(OperationCanceledException){}catch(Exception e){if(!ct.IsCancellationRequested)Status(e.Message,true);}
        finally{cancel.Cancel();if(job==cancel){job=null;output=null;progress.Value=0;Buttons();}}
    }
    void Copy(){
        try{if(editor.TextLength>0){Clipboard.SetText(editor.Text);Status("Copied");}}
        catch(ExternalException){Status("Clipboard is busy. Try Copy again.",true);}
    }
    void Accept(string text,bool fromOcr){
        Stop();request++;
        if(string.IsNullOrWhiteSpace(text)){Status("No readable words. Try a larger selection.",true);return;}
        raw=text;
        programEdit=true;
        editor.Text=fromOcr&&!opts.Lines?text.ReplaceLineEndings(" "):text.ReplaceLineEndings();
        programEdit=false;
        editor.SelectionStart=0;
        if(fromOcr&&opts.Copy)Copy();
        if(opts.Speak)Start();
    }
    void Paste(){
        try{
            if(Clipboard.ContainsText())Accept(Clipboard.GetText(),false);
            else if(Clipboard.GetImage() is Image img){using(img)Recognize(new Bitmap(img),false);}
            else Status("Copy text or an image first.",true);
        }catch(Exception ex){Status(ex.Message,true);}
    }
    void OpenImage(){
        using var d=new OpenFileDialog{Filter="Images|*.png;*.jpg;*.jpeg;*.bmp;*.tif;*.tiff;*.gif",RestoreDirectory=true};
        if(d.ShowDialog(this)!=DialogResult.OK)return;
        try{using var img=Image.FromFile(d.FileName);Recognize(new Bitmap(img),false);}
        catch{Status("Could not open this picture. Try a PNG or JPEG.",true);}
    }
    async void Recognize(Bitmap bitmap,bool selection){
        int seq=++request;Stop();Status("Finding text…");int mode=opts.Language;
        try{
            string text=await Task.Run(()=>{
                using(bitmap){
                    var img=Selection.Grayscale(bitmap);
                    return ocr.Read(img.pixels,img.width,img.height,mode);
                }
            });
            if(seq!=request||exiting)return;
            if(selection&&(opts.ShowReader||(!opts.Copy&&!opts.Speak)))Reveal();
            Accept(text,true);
        }catch(Exception e){if(seq==request&&!exiting)Status(e.Message,true);}
    }
}

using System.Runtime.InteropServices;
using static ReadSnap.Skin;
namespace ReadSnap;
sealed partial class Reader {
    [DllImport("user32.dll")]static extern bool RegisterHotKey(nint window,int id,uint mods,uint key);
    [DllImport("user32.dll")]static extern bool UnregisterHotKey(nint window,int id);
    bool dialog;
    Action<Bitmap?>? closeSelection;
    void UnregisterKeys(){for(int i=1;i<=3;i++)UnregisterHotKey(Handle,i);}
    void RegisterKeys(){
        UnregisterKeys();
        bool ok=false;
        for(int i=0;i<3;i++){
            int k=(opts.Shortcut+i)%3;
            uint mods=k==2?3u:6u;
            uint key=(uint)(k==0?Keys.D2:k==1?Keys.D3:Keys.Q);
            if(!RegisterHotKey(Handle,1,mods|0x4000,key))continue;
            keys.Text=shortcuts[k];ok=true;break;
        }
        List<string> conflicts=new();
        if(!ok){keys.Text="Shortcut busy";conflicts.Add("Select");}
        if(!RegisterHotKey(Handle,2,0x4003,(uint)Keys.S))conflicts.Add("Stop");
        if(!RegisterHotKey(Handle,3,0x4003,(uint)Keys.P))conflicts.Add("Pause");
        tray.Text="ReadSnap   "+keys.Text;menu.Items[1].Text="Select area   "+keys.Text;
        if(conflicts.Count>0)Status("Shortcut busy · "+string.Join(", ",conflicts)+". Use tray controls.",true);
    }
    protected override void WndProc(ref Message m){
        if(m.Msg==0x0312){
            if(m.WParam==1&&!dialog)CaptureScreen();
            if(m.WParam==2)Stop();
            if(m.WParam==3&&job!=null)Toggle();
            return;
        }
        if(m.Msg==Program.Wake&&Program.Wake!=0&&IsHandleCreated&&!selecting){Reveal();return;}
        base.WndProc(ref m);
    }
    protected override bool ProcessCmdKey(ref Message msg,Keys keyData){
        if(keyData==(Keys.Control|Keys.Enter)){Toggle();return true;}
        if(keyData==(Keys.Control|Keys.Q)){exiting=true;Close();return true;}
        return base.ProcessCmdKey(ref msg,keyData);
    }
    async void CaptureScreen(){
        if(selecting||exiting||dialog)return;
        selecting=true;Stop();request++;
        bool restore=Visible&&WindowState!=FormWindowState.Minimized;
        if(restore)Hide();
        var overlays=new List<Selection>();
        bool done=false;
        void Finish(Bitmap? crop){
            if(done){crop?.Dispose();return;}
            done=true;closeSelection=null;
            foreach(var s in overlays)s.Dispose();
            overlays.Clear();selecting=false;
            if(exiting){crop?.Dispose();return;}
            if(crop==null){if(restore)Reveal();return;}
            Recognize(crop,true);
        }
        closeSelection=Finish;
        try{
            await Task.Delay(185);
            if(exiting||done)return;
            // Freeze every display before showing a single overlay.
            var screens=Screen.AllScreens.OrderBy(s=>s.Bounds.Contains(Cursor.Position)).ToArray();
            foreach(var screen in screens)overlays.Add(new Selection(screen,Finish));
            if(overlays.Count==0)throw new InvalidOperationException("No active display.");
            foreach(var s in overlays)s.Show();
            overlays[^1].Activate();
        }catch(Exception ex){Finish(null);if(!exiting)Status(ex.Message,true);}
    }
    void Settings(){
        if(dialog)return;
        using var f=new Form{
            Text="ReadSnap settings",ClientSize=new Size(446,474),StartPosition=FormStartPosition.CenterParent,
            FormBorderStyle=FormBorderStyle.FixedDialog,ShowInTaskbar=false,AutoScaleMode=AutoScaleMode.Dpi,
            AutoScaleDimensions=new SizeF(96,96),MaximizeBox=false,MinimizeBox=false,BackColor=Paper,Font=Type(10),Icon=Icon
        };
        f.SuspendLayout();
        LabelAt(f,"Reading preferences",20,11,390,41,15,true);
        LabelAt(f,"Select area",22,59,155,31);
        var combo=Put(f,new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList},181,60,241,30);
        combo.Items.AddRange(shortcuts);combo.SelectedIndex=opts.Shortcut;
        LabelAt(f,"Text recognition",22,98,158,31);
        var lang=Put(f,new ComboBox{DropDownStyle=ComboBoxStyle.DropDownList},181,99,241,30);
        lang.Items.AddRange(["English + Hindi","Hindi","English"]);lang.SelectedIndex=opts.Language;
        var reveal=Put(f,new CheckBox{Text="Show reader after screen selection",Checked=opts.ShowReader},22,138,390,31);
        var lines=Put(f,new CheckBox{Text="Keep line breaks in copied text",Checked=opts.Lines},22,170,390,31);
        LabelAt(f,"Personal pronunciations",21,207,390,29,11,true);
        LabelAt(f,"One spelling per line for the Indian voices",22,235,395,24,9);
        var custom=Put(f,new TextBox{Multiline=true,PlaceholderText="Pune = पुणे",ScrollBars=ScrollBars.Vertical,Text=opts.Corrections,AcceptsReturn=true},22,266,400,88);
        LabelAt(f,"Ctrl + Alt + P   Pause or resume     •     Ctrl + Alt + S   Stop",22,362,412,37,9);
        Put(f,new ActionButton("Exit ReadSnap",Soft,Ink,(_,_)=>f.DialogResult=DialogResult.Abort),21,411,133,41);
        var cancel=Put(f,new ActionButton("Cancel",Paper,Ink,(_,_)=>f.DialogResult=DialogResult.Cancel),219,411,94,41);
        Put(f,new ActionButton("Save",Ink,Color.White,(_,_)=>f.DialogResult=DialogResult.OK),317,411,106,41);
        f.CancelButton=cancel;f.ResumeLayout(true);
        dialog=true;var result=f.ShowDialog(this);dialog=false;
        if(result==DialogResult.Abort){exiting=true;Close();return;}
        if(result!=DialogResult.OK)return;
        opts.Corrections=custom.Text;opts.ShowReader=reveal.Checked;opts.Lines=lines.Checked;
        opts.Language=lang.SelectedIndex;opts.Shortcut=combo.SelectedIndex;
        opts.Save();Status("Settings saved");RegisterKeys();Warm();
    }
}

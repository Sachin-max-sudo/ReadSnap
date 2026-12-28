using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace ReadSnap;
sealed class Selection : Form {
    readonly Bitmap image;
    readonly Action<Bitmap?> finish;
    readonly List<Point> stroke=new();
    Rectangle box;
    bool dragging;
    public Selection(Screen screen,Action<Bitmap?> done){
        finish=done;
        FormBorderStyle=FormBorderStyle.None;
        ShowInTaskbar=false;StartPosition=FormStartPosition.Manual;
        AutoScaleMode=AutoScaleMode.None;TopMost=true;DoubleBuffered=true;
        Cursor=Cursors.Cross;KeyPreview=true;
        var rect=screen.Bounds;
        image=new Bitmap(rect.Width,rect.Height,PixelFormat.Format32bppRgb);
        using(var g=Graphics.FromImage(image))g.CopyFromScreen(rect.Location,Point.Empty,rect.Size);
        Bounds=rect;
        Shown+=(_,_)=>Bounds=rect;
        KeyDown+=(_,e)=>{if(e.KeyCode==Keys.Escape)finish(null);};
        FormClosing+=(_,e)=>{if(e.CloseReason==CloseReason.UserClosing&&!Disposing){e.Cancel=true;BeginInvoke(()=>finish(null));}};
    }
    protected override void Dispose(bool disposing){if(disposing)image?.Dispose();base.Dispose(disposing);}
    protected override void OnPaint(PaintEventArgs e){
        var g=e.Graphics;
        g.DrawImageUnscaled(image,Point.Empty);
        using var scrim=new SolidBrush(Color.FromArgb(115,17,12,32));
        g.FillRectangle(scrim,ClientRectangle);
        if(!dragging){
            using var font=new Font("Segoe UI",12,FontStyle.Bold);
            string msg="Circle or drag over text     •     Release to read     •     Esc to cancel";
            var m=TextRenderer.MeasureText(msg,font);
            var panel=new Rectangle((Width-m.Width)/2-20,32,m.Width+40,m.Height+22);
            using var brush=new SolidBrush(Color.FromArgb(42,37,60));
            g.FillRectangle(brush,panel);
            TextRenderer.DrawText(g,msg,font,panel,Color.White,TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter);
        }else if(box.Width>0&&box.Height>0){
            var state=g.Save();g.SetClip(box);g.DrawImageUnscaled(image,0,0);g.Restore(state);
            using var line=new Pen(Color.FromArgb(255,161,100),Math.Max(2,DeviceDpi/48f));
            g.DrawRectangle(line,box);
            if(stroke.Count>2){g.SmoothingMode=SmoothingMode.AntiAlias;g.DrawLines(line,stroke.ToArray());}
        }
    }
    protected override void OnMouseDown(MouseEventArgs e){
        if(e.Button!=MouseButtons.Left){finish(null);return;}
        dragging=true;Capture=true;stroke.Clear();stroke.Add(e.Location);
        box=new Rectangle(e.Location,Size.Empty);Invalidate();
    }
    void Extend(Point p){
        p.X=Math.Clamp(p.X,0,image.Width);p.Y=Math.Clamp(p.Y,0,image.Height);
        box=Rectangle.FromLTRB(Math.Min(box.Left,p.X),Math.Min(box.Top,p.Y),Math.Max(box.Right,p.X),Math.Max(box.Bottom,p.Y));
        if(stroke.Count<5000)stroke.Add(p);
    }
    protected override void OnMouseMove(MouseEventArgs e){if(dragging){Extend(e.Location);Invalidate();}}
    protected override void OnMouseUp(MouseEventArgs e){
        if(!dragging)return;
        dragging=false;Capture=false;Extend(e.Location);
        if(box.Width<6||box.Height<6){Invalidate();return;}
        finish(image.Clone(box,PixelFormat.Format32bppRgb));
    }
    public static (byte[] pixels,int width,int height) Grayscale(Bitmap input){
        double scale=Math.Min(2.4,Math.Min(3800d/Math.Max(input.Width,input.Height),Math.Sqrt(9000000d/input.Width/input.Height)));
        int w=Math.Max(1,(int)(input.Width*scale)),h=Math.Max(1,(int)(input.Height*scale));
        using var size=new Bitmap(w,h,PixelFormat.Format32bppRgb);
        using(var g=Graphics.FromImage(size)){
            g.Clear(Color.White);g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.DrawImage(input,new Rectangle(0,0,w,h),0,0,input.Width,input.Height,GraphicsUnit.Pixel);
        }
        int width=w+28,height=h+28;
        byte[] result=new byte[width*height];Array.Fill(result,(byte)255);
        var data=size.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
        long total=0;
        try{
            byte[] row=new byte[w*4];
            for(int y=0;y<h;y++){
                Marshal.Copy(data.Scan0+y*data.Stride,row,0,row.Length);
                int offset=(y+14)*width+14;
                for(int x=0;x<w;x++){
                    int b=x*4;
                    byte gray=(byte)((row[b]*29+row[b+1]*150+row[b+2]*77)>>8);
                    result[offset+x]=gray;total+=gray;
                }
            }
        }finally{size.UnlockBits(data);}
        if(total<115L*w*h){
            for(int y=14;y<14+h;y++)for(int x=14;x<14+w;x++){
                int i=y*width+x;result[i]=(byte)(255-result[i]);
            }
        }
        return(result,width,height);
    }
}

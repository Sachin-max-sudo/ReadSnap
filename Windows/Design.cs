using System.Drawing.Drawing2D;
namespace ReadSnap;
static class Skin {
    public static readonly Color Paper=Color.FromArgb(248,247,245), Ink=Color.FromArgb(42,37,60),
        Accent=Color.FromArgb(255,170,118),Green=Color.FromArgb(18,114,89),Muted=Color.FromArgb(100,96,116),
        Soft=Color.FromArgb(240,237,244),Border=Color.FromArgb(222,218,230);
    public static Font Type(float size,bool bold=false)=>new("Segoe UI",size,bold?FontStyle.Bold:FontStyle.Regular);
    public static GraphicsPath Round(RectangleF r,float radius){
        var path=new GraphicsPath();
        float d=Math.Min(radius*2,Math.Min(r.Width,r.Height));
        path.AddArc(r.Left,r.Top,d,d,180,90);path.AddArc(r.Right-d,r.Top,d,d,270,90);
        path.AddArc(r.Right-d,r.Bottom-d,d,d,0,90);path.AddArc(r.Left,r.Bottom-d,d,d,90,90);path.CloseFigure();return path;
    }
    public static void Fill(Graphics g,Rectangle r,int radius,Color c){
        using var brush=new SolidBrush(c);using var path=Round(r,radius);g.FillPath(brush,path);
    }
}
sealed class ActionButton:Button {
    bool hover;
    public ActionButton(string text,Color bg,Color fg,EventHandler click){
        Text=text;BackColor=bg;ForeColor=fg;Font=Skin.Type(10,true);
        FlatStyle=FlatStyle.Flat;FlatAppearance.BorderSize=0;Cursor=Cursors.Hand;
        SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);
        Click+=click;
    }
    protected override void OnMouseEnter(EventArgs e){base.OnMouseEnter(e);hover=true;Invalidate();}
    protected override void OnMouseLeave(EventArgs e){base.OnMouseLeave(e);hover=false;Invalidate();}
    protected override void OnPaint(PaintEventArgs e){
        var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
        var rect=ClientRectangle;rect.Inflate(-1,-1);
        var old=g.Save();g.TranslateTransform(-Left,-Top);
        if(Parent!=null){
            using var pe=new PaintEventArgs(g,Bounds);
            InvokePaintBackground(Parent,pe);InvokePaint(Parent,pe);
        }
        g.Restore(old);
        Skin.Fill(g,rect,Math.Max(6,Height/4),!Enabled?Skin.Soft:hover?ControlPaint.Light(BackColor,.19f):BackColor);
        TextRenderer.DrawText(g,Text,Font,rect,Enabled?ForeColor:Skin.Muted,TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.NoPrefix);
        if(Focused&&ShowFocusCues){rect.Inflate(-5,-5);ControlPaint.DrawFocusRectangle(g,rect,ForeColor,BackColor);}
    }
}
sealed class Banner:Panel {
    public Banner(){DoubleBuffered=true;BackColor=Skin.Paper;TabStop=false;}
    protected override void OnPaint(PaintEventArgs e){
        var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
        float k=Height/138f;
        using var shape=Skin.Round(new RectangleF(0,0,Width-1,Height-1),19*k);
        using var bg=new LinearGradientBrush(ClientRectangle,Skin.Ink,Color.FromArgb(70,58,93),0f);
        g.FillPath(bg,shape);
        using var heading=Skin.Type(18,true);
        TextRenderer.DrawText(g,"Read from screen",heading,new Point((int)(20*k),(int)(16*k)),Color.White);
        g.TranslateTransform(Width-106*k,Height/2f);g.ScaleTransform(k,k);
        using var dots=new SolidBrush(Color.FromArgb(60,255,255,255));
        for(int x=-84;x<=84;x+=8)for(int y=-52;y<=52;y+=8)g.FillEllipse(dots,x,y,1.3f,1.3f);
        using var p=new Pen(Color.FromArgb(245,233,233),2.3f){StartCap=LineCap.Round,EndCap=LineCap.Round,LineJoin=LineJoin.Round};
        foreach(int i in new[]{1,-1})foreach(int j in new[]{1,-1}){
            g.DrawLines(p,new Point[]{new(47*i,41*j),new(68*i,41*j),new(68*i,23*j)});
        }
        int[] bars=[6,12,20,12,30,46,24,66,39,17,42,17,23,12,5];
        using var grad=new LinearGradientBrush(new Point(0,-34),new Point(0,34),Color.FromArgb(255,217,133),Color.FromArgb(255,116,78));
        for(int n=0;n<bars.Length;n++){
            using var bar=Skin.Round(new RectangleF((n-7)*7-2.25f,-bars[n]/2f,4.5f,bars[n]),2.25f);
            g.FillPath(grad,bar);
        }
    }
}

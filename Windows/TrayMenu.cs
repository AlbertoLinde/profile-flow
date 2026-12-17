using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using System.Runtime.InteropServices;
using Microsoft.Win32;

internal sealed class TrayMenu : ContextMenuStrip {
 [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
 readonly float scale;
 readonly Color muted, hover, line, accent;
 readonly Font title, caption, body;
 [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(Point point,uint flags);
 [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr monitor,int type,out uint x,out uint y);
 static float MonitorScale(){
  uint x,y;
  try{
   if(GetDpiForMonitor(MonitorFromPoint(Cursor.Position,2),0,out x,out y)==0 && x>0)return x/96f;
  }catch(DllNotFoundException){}catch(EntryPointNotFoundException){}
  using(var g=Graphics.FromHwnd(IntPtr.Zero))return g.DpiX/96f;
 }
 int Px(int n){return (int)Math.Round(n*scale);}

 public TrayMenu(string theme) {
  scale=MonitorScale();
  bool dark=theme=="dark" || (theme=="system" && Convert.ToInt32(Registry.GetValue(
   @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",1))==0);
  BackColor=dark?Color.FromArgb(36,36,40):Color.White;
  ForeColor=dark?Color.WhiteSmoke:Color.FromArgb(30,30,34);
  muted=dark?Color.Silver:Color.FromArgb(104,104,115);
  hover=dark?Color.FromArgb(60,60,68):Color.FromArgb(241,241,247);
  line=dark?Color.FromArgb(70,70,76):Color.FromArgb(228,228,234);
  accent=Color.FromArgb(106,86,226);
  if(SystemInformation.HighContrast){
   BackColor=SystemColors.Menu;ForeColor=muted=line=SystemColors.MenuText;
   hover=accent=SystemColors.Highlight;
  }
  // Pixel units keep type and geometry on the same monitor's scale.
  title=new Font("Segoe UI Semibold",Px(14),FontStyle.Regular,GraphicsUnit.Pixel);
  caption=new Font("Segoe UI",Px(12),FontStyle.Regular,GraphicsUnit.Pixel);
  body=new Font("Segoe UI",Px(13),FontStyle.Regular,GraphicsUnit.Pixel);
  ShowImageMargin=false;ShowCheckMargin=false;MinimumSize=new Size(Px(266),0);
  Renderer=new Surface(line,Px(13));
  Padding=new Padding(0,Px(5),0,Px(5));
  AccessibleName="ProfileFlow";
 }
 protected override void Dispose(bool disposing){
  if(disposing){title.Dispose();caption.Dispose();body.Dispose();}
  base.Dispose(disposing);
 }
 sealed class Surface : ToolStripRenderer {
  readonly Color edge;
  readonly int inset;
  public Surface(Color color,int padding){edge=color;inset=padding;}
  protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e){e.Graphics.Clear(e.ToolStrip.BackColor);}
  protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e){
   using(var p=new Pen(edge))e.Graphics.DrawRectangle(p,0,0,e.ToolStrip.Width-1,e.ToolStrip.Height-1);
  }
  protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e){
   using(var p=new Pen(edge))e.Graphics.DrawLine(p,inset,e.Item.Height/2,e.Item.Width-inset,e.Item.Height/2);
  }
 }
 sealed class Row : ToolStripMenuItem {
  readonly TrayMenu root;
  readonly int height;
  public Profile person;
  public string hint,detail;
  public bool? routing {get;set;}
  public Row(TrayMenu owner,string label,int h):base(label){root=owner;height=h;AutoSize=false;Size=GetPreferredSize(Size.Empty);}
  public override Size GetPreferredSize(Size constraint){
   return root==null?base.GetPreferredSize(constraint):new Size(root.Px(266),root.Px(height));
  }
  protected override void OnPaint(PaintEventArgs e){root.PaintRow(e.Graphics,this);}
 }
 public ToolStripMenuItem AddRow(string label,Action action=null,string hint="",Profile person=null,
                                 string detail=null,bool? routing=null,ToolStripMenuItem parent=null){
  var item=new Row(this,label,detail==null?32:50){hint=hint,person=person,detail=detail,routing=routing};
  item.AccessibleDescription=detail??hint;
  if(action!=null)item.Click+=(s,e)=>action();
  if(parent==null)Items.Add(item);
  else {
   if(!parent.HasDropDownItems){
    var menu=(ToolStripDropDownMenu)parent.DropDown;
    menu.MinimumSize=MinimumSize;menu.MaximumSize=new Size(Px(266),Px(520));menu.ShowImageMargin=false;menu.ShowCheckMargin=false;
    menu.BackColor=BackColor;menu.ForeColor=ForeColor;menu.Renderer=Renderer;
   }
   parent.DropDownItems.Add(item);
  }
  return item;
 }
 public void Divide(){Items.Add(new ToolStripSeparator{AutoSize=false,Size=new Size(Px(266),Px(9))});}
 void Pill(Graphics g,Color c,int x,int y,int w,int h,int radius=0){
  using(var path=new GraphicsPath())
  using(var brush=new SolidBrush(c)){
   int d=radius>0?2*radius:h;
   path.AddArc(x,y,d,d,180,90);path.AddArc(x+w-d,y,d,d,270,90);
   path.AddArc(x+w-d,y+h-d,d,d,0,90);path.AddArc(x,y+h-d,d,d,90,90);
   path.CloseFigure();g.FillPath(brush,path);
  }
 }
 void PaintRow(Graphics g,Row item){
  g.SmoothingMode=SmoothingMode.AntiAlias;
  int cy=item.Height/2,x=Px(15),right=item.Width-Px(15);
  bool focus=item.Selected||item.Pressed;
  Color ink=focus&&SystemInformation.HighContrast?SystemColors.HighlightText:ForeColor;
  Color sub=focus&&SystemInformation.HighContrast?ink:muted;
  if(focus)Pill(g,hover,Px(6),0,item.Width-Px(12),item.Height,Px(7));
  const TextFormatFlags flags=TextFormatFlags.NoPadding|TextFormatFlags.NoPrefix|TextFormatFlags.SingleLine|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis;
  if(item.routing.HasValue){
   Pill(g,Color.FromArgb(29,29,34),x,cy-Px(14),Px(28),Px(28),Px(7));
   StatusGlyph.Draw(g,x+Px(5),cy-Px(9),Px(18),Color.White);
   x+=Px(36);
   bool on=item.routing.Value;
   Pill(g,on?accent:muted,right-Px(32),cy-Px(9),Px(32),Px(18));
   g.FillEllipse(Brushes.White,right-Px(on?16:30),cy-Px(7),Px(14),Px(14));
   right-=Px(37);
  }else if(item.person!=null){
   var p=item.person;
   var circle=new Rectangle(x,cy-Px(10),Px(20),Px(20));
   using(var brush=new SolidBrush(ColorTranslator.FromHtml(p.color)))g.FillEllipse(brush,circle);
   TextRenderer.DrawText(g,p.initial,caption,circle,Color.White,flags|TextFormatFlags.HorizontalCenter);
   x+=Px(28);
  }
  if(item.HasDropDownItems&&!item.routing.HasValue){
   using(var pen=new Pen(sub,1.4f*scale)){
    pen.LineJoin=LineJoin.Round;
    g.DrawLines(pen,new[]{new Point(right-Px(6),cy-Px(4)),new Point(right-Px(2),cy),new Point(right-Px(6),cy+Px(4))});
   }
   right-=Px(18);
  }else if(!String.IsNullOrEmpty(item.hint)){
   TextRenderer.DrawText(g,item.hint,caption,new Rectangle(x,0,right-x,item.Height),sub,flags|TextFormatFlags.Right);
   right-=Px(62);
  }
  int h=item.detail==null?item.Height:Px(21);
  TextRenderer.DrawText(g,item.Text,item.routing.HasValue?title:body,new Rectangle(x,item.detail==null?0:Px(5),right-x,h),ink,flags);
  if(item.detail!=null)TextRenderer.DrawText(g,item.detail,caption,new Rectangle(x,Px(25),right-x,Px(19)),sub,flags);
 }
 protected override bool ProcessCmdKey(ref Message message,Keys keyData){
  if((keyData&Keys.Modifiers)==Keys.Control){
   Keys key=keyData&Keys.KeyCode;
   string shortcut="Ctrl+"+(key==Keys.Oemcomma?",":key>=Keys.D1&&key<=Keys.D9?((int)key-(int)Keys.D0).ToString():key.ToString());
   foreach(ToolStripItem item in Items){
    var row=item as Row;
    if(row!=null&&row.hint==shortcut){Close();row.PerformClick();return true;}
   }
  }
  return base.ProcessCmdKey(ref message,keyData);
 }
 internal static Point Position(Rectangle area,Rectangle screen,Size size,int gap){
  int x=area.Left>screen.Left?area.Left+gap:area.Right-gap-size.Width;
  int y=area.Top>screen.Top?area.Top+gap:area.Bottom-gap-size.Height;
  return new Point(Math.Max(area.Left,x),Math.Max(area.Top,y));
 }
 public void Open(Screen screen){
  Rectangle area=screen.WorkingArea;
  MaximumSize=new Size(Math.Min(area.Width,Px(266)),Math.Min(Px(520),area.Height-Px(16)));
  var size=GetPreferredSize(Size.Empty);
  Show(Position(area,screen.Bounds,size,Px(8)));
  SetForegroundWindow(Handle);
 }
}

using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Collections.Generic;
using System.Windows.Forms;
using Microsoft.Win32;

internal static class StatusGlyph {
 [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr hIcon);
 [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
 // Use the original 16-point fork without shrinking a second, padded tile.
 public static Icon Create(bool paused) {
  bool light = Convert.ToInt32(Registry.GetValue(
   @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
   "SystemUsesLightTheme",0)) == 1;
  int size=Math.Max(16,GetSystemMetrics(49));
  Color ink=SystemInformation.HighContrast ? SystemColors.WindowText :
    light ? Color.FromArgb(24,24,27) : Color.White;
  using(var bitmap=new Bitmap(size,size))
  using(var g=Graphics.FromImage(bitmap))
  {
   Draw(g,0,0,size,Color.FromArgb(paused ? 130 : 255,ink));
   IntPtr handle=bitmap.GetHicon();
   try {using(var icon=Icon.FromHandle(handle))return (Icon)icon.Clone();}
   finally {DestroyIcon(handle);}
  }
 }
 public static void Draw(Graphics g,int x,int yOrigin,int size,Color color){
  var state=g.Save();
  g.TranslateTransform(x,yOrigin);
  using(var pen=new Pen(color,1.65f)) {
   g.SmoothingMode=SmoothingMode.AntiAlias;
   g.ScaleTransform(size/16f,size/16f);
   pen.StartCap=pen.EndCap=LineCap.Round;pen.LineJoin=LineJoin.Round;
   g.DrawLine(pen,1.5f,8,5.7f,8);
   foreach(int sign in new[]{-1,1}){
    float y=8+sign*4.5f;
    g.DrawBezier(pen,5.7f,8,7.3f,8,8.1f,8+sign*.9f,9,8+sign*2.3f);
    g.DrawLines(pen,new[]{new PointF(9,8+sign*2.3f),new PointF(10.5f,y),new PointF(14,y)});
    g.DrawLines(pen,new[]{new PointF(12,y-1.9f),new PointF(14,y),new PointF(12,y+1.9f)});
   }
  }
  g.Restore(state);
 }
}

// Register only a dedicated app window that presents its one-use caption.
// Retain normal window controls and Alt+Tab navigation.
internal class TrayWindows {
 [ComImport,Guid("56FDF342-FD6D-11d0-958A-006097C9A090"),InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface ITaskbarList {
  void HrInit();
  void AddTab(IntPtr window);
  void DeleteTab(IntPtr window);
 }
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr FindWindow(string cls,string title);
 [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
 [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr h,int cmd);
 [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool SetProp(IntPtr h,string name,IntPtr data);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr GetProp(IntPtr h,string name);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr RemoveProp(IntPtr h,string name);
 readonly string marker="ProfileFlow-"+Guid.NewGuid().ToString("N");
 readonly Dictionary<IntPtr,string> owned=new Dictionary<IntPtr,string>();
 ITaskbarList bar;
 bool hidden;
 public void Visibility(bool tray) {
  hidden=tray;
  foreach(IntPtr h in new List<IntPtr>(owned.Keys))Apply(h);
 }
 bool Valid(IntPtr h){
  if(GetProp(h,marker)!=IntPtr.Zero)return true;
  owned.Remove(h);return false;
 }
 void Apply(IntPtr h){
  if(!Valid(h))return;
  try {
   if(bar==null) {
    bar=(ITaskbarList)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("56FDF344-FD6D-11d0-958A-006097C9A090")));
    bar.HrInit();
   }
   if(hidden)bar.DeleteTab(h);else bar.AddTab(h);
  }catch(COMException){bar=null;}
 }
 public bool Attach(string key,string page) {
  Guid parsed;
  if(!Guid.TryParseExact(key,"N",out parsed))return false;
  IntPtr h=FindWindow("Chrome_WidgetWin_1","ProfileFlow "+key);
  if(h==IntPtr.Zero)return false;
  uint pid;GetWindowThreadProcessId(h,out pid);
  try{
   using(var p=Process.GetProcessById((int)pid))
    if(p.ProcessName!="msedge"&&p.ProcessName!="chrome")return false;
  }catch(ArgumentException){return false;}
  if(!SetProp(h,marker,new IntPtr(1)))return false;
  owned[h]=page;Apply(h);
  var settle=new Timer{Interval=750};
  settle.Tick+=(s,e)=>{settle.Stop();settle.Dispose();Apply(h);};
  settle.Start();
  return true;
 }
 public bool Restore(string page) {
  foreach(IntPtr h in new List<IntPtr>(owned.Keys)){
   if(!Valid(h))continue;
   if(page==null?!IsIconic(h):owned[h]!=page)continue;
   if(IsIconic(h))ShowWindowAsync(h,9);
   SetForegroundWindow(h);Apply(h);return true;
  }
  return false;
 }
 public void Release(){
  foreach(IntPtr h in new List<IntPtr>(owned.Keys))if(Valid(h))RemoveProp(h,marker);
 }
}

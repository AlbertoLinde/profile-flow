using System;
using System.IO;
using System.Text;
using System.Drawing;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Diagnostics;
using System.Threading;
using System.Windows.Forms;
using System.Web.Script.Serialization;
using System.Runtime.InteropServices;
using Microsoft.Win32;
using System.Collections.Generic;

class Host : Form {
 public static string Read(string name){using(var input=new StreamReader(typeof(Host).Assembly.GetManifestResourceStream(name)))return input.ReadToEnd();}
 static string dir=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"ProfileFlow");
 static string file=Path.Combine(dir,"settings.json");
 static JavaScriptSerializer json=new JavaScriptSerializer{MaxJsonLength=8000000};
 Data d=new Data();
 List<Profile> ps;
 Dictionary<string,Link> requests=new Dictionary<string,Link>();
 Link last;
 DateTime opened;
 NotifyIcon tray;
 readonly TrayWindows windows=new TrayWindows();
 bool altAtStart;
 Icon glyph;
 System.Windows.Forms.Timer resumeTimer;
 bool test;
 string baseURL,token="/"+Guid.NewGuid().ToString("N")+"/";
 static string[] pages={"MenuBar","Settings","Rules","Profiles","Onboarding","Picker"};
 static string[] names={"clip","pause","rules"};
 [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hwnd,int id,uint mod,int vk);
 [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr hwnd,int id);
 bool BindOne(int id,string value){
  var k=value.Split('+');
  uint m=(uint)((k.Contains("Alt")?1:0)|(k.Contains("Ctrl")?2:0)|(k.Contains("Shift")?4:0));
  int vk=k.Last().Length==1?(int)k.Last()[0]:(int)Keys.F1+Int32.Parse(k.Last().Substring(1))-1;
  return RegisterHotKey(Handle,id,m|16384,vk);
 }
 void Bind(){
  for(int i=0;i<names.Length;i++)BindOne(i+1,d.keys[names[i]]);
 }
 void ChangeShortcut(string key,string value){
  int id=Array.IndexOf(names,key)+1;
  if(id==0||!System.Text.RegularExpressions.Regex.IsMatch(value??"",@"\A(?:Ctrl\+(?:Alt\+)?|Alt\+)(?:Shift\+)?(?:[A-Z0-9]|F(?:[1-9]|10|11))\z"))
   throw new Exception("Use Ctrl or Alt with a letter, number or F1–F11.");
  if(d.keys.Any(pair=>pair.Key!=key&&pair.Value==value))throw new Exception("Already used by ProfileFlow. Choose another shortcut.");
  if(!test){
   UnregisterHotKey(Handle,id);
   if(!BindOne(id,value)){
    BindOne(id,d.keys[key]);
    throw new Exception("Shortcut unavailable. Choose another combination.");
   }
  }
  d.keys[key]=value;
 }
 protected override void WndProc(ref Message m){
  if(m.Msg==0x312){
   try{
    if(m.WParam.ToInt32()==1)Route(Clipboard.GetText().Trim(),true);
    if(m.WParam.ToInt32()==2){Expire();Pause(d.pause==null?"1h":null);Save();tray.ShowBalloonTip(1500,"ProfileFlow",d.pause==null?"Routing on":"Routing paused",ToolTipIcon.Info);}
    if(m.WParam.ToInt32()==3)ShowPage("Rules");
   }catch(Exception e){MessageBox.Show(e.Message,"ProfileFlow");}
  }base.WndProc(ref m);
 }
 static long Now(){return DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();}
 void Expire(){if(d.pause!=null&&d.until<=Now()){d.pause=null;RefreshTray();}}
 void RefreshTray(){
  if(tray==null)return;
  var previous=glyph;glyph=StatusGlyph.Create(d.pause!=null);tray.Icon=glyph;
  if(previous!=null)previous.Dispose();
  tray.Text=d.pause==null?"ProfileFlow":"ProfileFlow · Paused";
  if(resumeTimer!=null){resumeTimer.Dispose();resumeTimer=null;}
  if(d.pause!=null&&d.pause!="manual"){
   resumeTimer=new System.Windows.Forms.Timer{Interval=(int)Math.Min(int.MaxValue,Math.Max(100,d.until-Now()+100))};
   resumeTimer.Tick+=(s,e)=>{Expire();if(d.pause!=null)RefreshTray();};resumeTimer.Start();
  }
 }
 void PreferencesChanged(object sender,UserPreferenceChangedEventArgs e){if(IsHandleCreated&&!IsDisposed)BeginInvoke(new Action(RefreshTray));}
 void Pause(string mode){
  d.pause=mode;d.until=mode=="manual"?9000000000000L:mode=="tomorrow"?new DateTimeOffset(DateTime.Today.AddDays(1).AddHours(9)).ToUnixTimeMilliseconds():Now()+3600000;RefreshTray();
 }
 void Save(){
  for(int i=0;i<ps.Count;i++){ps[i].order=i;d.profiles[ps[i].id]=ps[i];}
  if(test)return;
  File.WriteAllText(file+".new",json.Serialize(d));
  if(File.Exists(file))File.Replace(file+".new",file,null);else File.Move(file+".new",file);
 }
 static void Register(){
  string path="\""+Application.ExecutablePath+"\"";
  string key=@"Software\Clients\StartMenuInternet\ProfileFlow";
  using(var k=Registry.CurrentUser.CreateSubKey(key)){
   k.SetValue("","ProfileFlow");k.CreateSubKey(@"shell\open\command").SetValue("",path);
   var c=k.CreateSubKey("Capabilities");c.SetValue("ApplicationName","ProfileFlow");c.SetValue("ApplicationDescription","Open links in the right browser profile");
   c.SetValue("ApplicationIcon",path+",0");
   foreach(string s in new[]{"http","https"})c.CreateSubKey("URLAssociations").SetValue(s,"ProfileFlow.URL");
  }
  using(var k=Registry.CurrentUser.CreateSubKey(@"Software\Classes\ProfileFlow.URL")){
   k.SetValue("","ProfileFlow URL");k.SetValue("URL Protocol","");k.CreateSubKey(@"shell\open\command").SetValue("",path+" \"%1\"");
  }
  Registry.CurrentUser.CreateSubKey(@"Software\RegisteredApplications").SetValue("ProfileFlow",key+@"\Capabilities");
  Process.Start("ms-settings:defaultapps?registeredAppUser=ProfileFlow");
 }

 TrayMenu popup;
 void ShowTray(){
  Expire();
  if(popup!=null)popup.Close();
  var menu=popup=new TrayMenu(d.appearance);
  menu.Closed+=(s,e)=>{if(popup==menu)popup=null;BeginInvoke(new Action(menu.Dispose));};
  Action<Input> run=input=>BeginInvoke(new Action(()=>{
   try{Api(input);}catch(Exception ex){MessageBox.Show(ex.Message,"ProfileFlow");}
  }));
  bool on=d.pause==null;
  var status=on?"Routing on · "+d.rules.Count+(d.rules.Count==1?" rule":" rules"):
   d.pause=="manual"?"Routing paused":"Paused until "+DateTimeOffset.FromUnixTimeMilliseconds(d.until).LocalDateTime.ToString("g");
  var header=menu.AddRow("ProfileFlow",on?null:(Action)(()=>run(new Input{action="pause"})),detail:status,routing:on);
  header.AccessibleName=on?"Pause routing":"Resume routing";
  if(on){
   menu.AddRow("For 1 hour",()=>run(new Input{action="pause",mode="1h"}),parent:header);
   menu.AddRow("Until tomorrow",()=>run(new Input{action="pause",mode="tomorrow"}),parent:header);
   menu.AddRow("Until I resume",()=>run(new Input{action="pause",mode="manual"}),parent:header);
  }
  menu.Divide();
  var profiles=ps.Where(p=>p.visible).ToList();
  Func<Profile,string> label=p=>profiles.Count(x=>x.name==p.name)>1?p.name+" · "+p.browser:p.name;
  if(last!=null&&profiles.Count>0){
   var recent=last;
   var reopen=menu.AddRow("Reopen in…",detail:recent.host+recent.path);
   foreach(var p in profiles)menu.AddRow(label(p),()=>{
    if(last!=recent)return;
    var rule=recent.Match(d.rules);
    bool update=rule!=null&&rule.profileID!=p.id&&MessageBox.Show("Update the matching rule too?","ProfileFlow",MessageBoxButtons.YesNo)==DialogResult.Yes;
    if(last==recent)run(new Input{action="reopen",profile=p.id,value=update?"update":""});
   },person:p,parent:reopen);
   menu.Divide();
  }
  int i=0;
  foreach(var p in profiles){
   i++;
   menu.AddRow(label(p),()=>run(new Input{action="new",profile=p.id}),i<=9?"Ctrl+"+i:"",p);
  }
  if(i>0)menu.Divide();
  foreach(var page in new[]{"Rules","Profiles","Settings"})
   menu.AddRow(page+"…",()=>run(new Input{action="page",value=page}),"Ctrl+"+(page=="Settings"?",":page.Substring(0,1)));
  menu.Divide();
  menu.AddRow("Quit ProfileFlow",()=>run(new Input{action="quit"}),"Ctrl+Q");
  menu.Open(Screen.FromPoint(Cursor.Position));
 }
 void ShowPage(string page,string q=""){
  if(page=="MenuBar"){ShowTray();return;}
  if(page!="Picker"&&windows.Restore(page))return;
  var edge=Browsers.Find(@"Microsoft\Edge\Application\msedge.exe")??Browsers.Find(@"Google\Chrome\Application\chrome.exe");
  if(edge==null)throw new Exception("Install Microsoft Edge or Chrome for the ProfileFlow window.");
  string size=page=="Picker"?"440,590":page=="Settings"?"780,790":page=="Onboarding"?"780,675":"1120,875";
  Process.Start(new ProcessStartInfo(edge,"--user-data-dir=\""+Path.Combine(dir,"UI")+"\" --no-first-run --no-default-browser-check --disable-background-mode --window-size="+size+" --app="+baseURL+token+page+".dc.html"+q){UseShellExecute=false});
 }
 void Launch(string id,Link link){
  if(!test)Browsers.Open(ps.Find(x=>x.id==id),link);
  if(link!=null){last=link;opened=DateTime.Now;d.last=id;}
 }
 void Route(string arg,bool force,bool altPressed=false){
  if(arg=="--tray")return;
  if(arg=="--welcome"){ShowPage("Onboarding");return;}
  if(arg==""){ShowPage(d.onboard?"Rules":"Onboarding");return;}
  var link=new Link(arg);Expire();
  string id=link.Target(d,ps,force||((d.alt||d.unknown==3)&&(altPressed||AltHeld())));
  if(id!=null){try{Launch(id,link);Save();return;}catch(Exception ex){MessageBox.Show(ex.Message,"ProfileFlow");}}
  if(!ps.Any(p=>p.visible)){MessageBox.Show("Show a browser profile in the picker first.","ProfileFlow");ShowPage("Profiles");return;}
  var key=Guid.NewGuid().ToString("N");if(requests.Count>=128)requests.Remove(requests.Keys.First());requests[key]=link;ShowPage("Picker","?id="+key);
 }
 public class Input {
  public string action,id,profile,key,value,mode,appearance,fallback,scopeName;
  public bool alt,login,menubar,fullTray;
  public int unknown,scope;
  public Profile[] profiles;
  public List<Rule> rules;
 }
 public class Backup {
  public List<Rule> rules;
  public Dictionary<string,string> profiles;
  public int version;
 }
 static void Validate(Rule r){
  if(!new[]{"domain","subdomain","path","exact"}.Contains(r.type)||String.IsNullOrWhiteSpace(r.pattern)||String.IsNullOrEmpty(r.profileID))throw new Exception("Invalid rule.");
  if(r.type=="exact")r.pattern=new Link(r.pattern).exact;
  else {
   var u=new Link("https://"+System.Text.RegularExpressions.Regex.Replace(r.pattern,@"^https?://",""));
   r.pattern=r.type=="path"?u.host+u.path:u.host;
  }
  if(String.IsNullOrEmpty(r.id))r.id=Guid.NewGuid().ToString();
 }
 object Api(Input a){
  Expire();Link link;requests.TryGetValue(a.id??"",out link);
  bool http=false,https=false;
  if(!test&&(a.action=="state"||a.action=="status")){http=DefaultBrowser.Handles("http");https=DefaultBrowser.Handles("https");}
  switch(a.action){
   case "status":return new{http,https,isDefault=http&&https};
   case "window":return !test&&pages.Contains(a.value)&&windows.Attach(a.key,a.value);
   case "state":return new{d=new{d.rules,d.pause,d.last,d.fallback,d.alt,d.scope,d.login,d.menubar,d.fullTray,d.unknown,d.keys,d.appearance,d.until},ps,link,last,minutes=last==null?0:(int)(DateTime.Now-opened).TotalMinutes,http,https,isDefault=http&&https,desktop=!test};
   case "pause":Pause(a.mode);break;
   case "page":if(!pages.Contains(a.value)||a.value=="Picker")throw new Exception("Invalid page.");if(!test)ShowPage(a.value);return true;
   case "scan":if(!test)ps=Browsers.Scan(d);break;
   case "default":if(!test)Register();break;
   case "rules":foreach(var r in a.rules)Validate(r);d.rules=a.rules;break;
   case "profiles":
    var ordered=new List<Profile>();
    foreach(var p in a.profiles){
     var x=ps.Find(y=>y.id==p.id);if(x==null||ordered.Contains(x))continue;
     if(!String.IsNullOrWhiteSpace(p.name)){x.name=p.name;x.initial=p.name.Substring(0,1).ToUpper();}
     x.visible=p.visible;ordered.Add(x);
    }
    ps=ordered.Concat(ps.Except(ordered)).ToList();break;
   case "onboard":d.onboard=true;break;
   case "prefs":
    if(!test&&a.login!=d.login)using(var k=Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run")){
     if(a.login)k.SetValue("ProfileFlow","\""+Application.ExecutablePath+"\" --tray");else k.DeleteValue("ProfileFlow",false);
    }
    d.fullTray=a.fullTray;d.login=a.login;d.menubar=a.menubar;if(!test){tray.Visible=a.menubar;windows.Visibility(a.menubar);}
    d.alt=a.alt;d.appearance=a.appearance;d.unknown=a.unknown;d.scope=a.scope;d.fallback=a.fallback;break;
   case "keys":
    ChangeShortcut(a.key,a.value);break;
   case "open":
    if(link==null)throw new Exception("This link has expired.");
    if(a.rules!=null)Validate(a.rules.Single());
    Launch(a.profile,link);
    if(a.rules!=null){var r=a.rules.Single();d.rules.Insert(0,r);if(a.scopeName!=null)d.scopes[link.domain]=r.type;}
    break;
   case "undo":d.rules.RemoveAll(r=>r.id==a.value);break;
   case "new":Launch(a.profile,null);break;
   case "reopen":
    if(last!=null){Launch(a.profile,last);var rule=last.Match(d.rules);if(rule!=null&&a.value=="update")rule.profileID=a.profile;}break;
   case "release":requests.Remove(a.id);return true;
   case "quit":if(!test)BeginInvoke(new Action(Application.Exit));return true;
   case "export":
    if(test)return true;
    using(var panel=new SaveFileDialog{FileName="ProfileFlow Rules.json",Filter="JSON files|*.json"}){
     if(panel.ShowDialog()!=DialogResult.OK)return false;
     File.WriteAllText(panel.FileName,json.Serialize(new Backup{version=1,rules=d.rules,profiles=ps.ToDictionary(p=>p.id,p=>p.name)}));
    }break;
   case "import":
    if(test)return true;
    using(var panel=new OpenFileDialog{Filter="JSON files|*.json"}){
     if(panel.ShowDialog()!=DialogResult.OK)return false;
     if(new FileInfo(panel.FileName).Length>8000000)throw new Exception("Rules file is too large.");
     var b=json.Deserialize<Backup>(File.ReadAllText(panel.FileName));
     if(b.version!=1||b.rules==null)throw new Exception("Invalid backup.");
     foreach(var r in b.rules)Validate(r);
     foreach(var r in b.rules)if(!d.rules.Any(x=>x.id==r.id))d.rules.Add(r);
    }break;
   default:throw new Exception("Unsupported action.");
  }
  Save();return true;
 }
 void Serve(TcpClient client){
  using(client)try{
   client.ReceiveTimeout=4000;
   var stream=client.GetStream();
   var reader=new StreamReader(stream,Encoding.ASCII);
   string[] req=reader.ReadLine().Split(' ');string route=req[1].Split('?')[0];
   if(!route.StartsWith(token,StringComparison.Ordinal))return;
   string key=route.Substring(token.Length),line;int n=0;bool auth=false,host=false,alt=false;
   while(!String.IsNullOrEmpty(line=reader.ReadLine())){
    if(line.StartsWith("Content-Length:",StringComparison.OrdinalIgnoreCase))n=Int32.Parse(line.Split(':')[1]);
    if(line.Equals("X-ProfileFlow-Alt: 1",StringComparison.OrdinalIgnoreCase))alt=true;
    if(line.Equals("X-ProfileFlow: app",StringComparison.OrdinalIgnoreCase))auth=true;
    if(line.Equals("Host: "+baseURL.Substring(7),StringComparison.OrdinalIgnoreCase))host=true;
   }
   if(!host||n<0||n>8000000)return;
   string result="",mime="application/javascript";byte[] asset=null;
   if(key=="api"&&auth&&req[0]=="POST"){
    var chars=new char[n];if(reader.ReadBlock(chars,0,n)!=n)return;
    var body=WebUtility.UrlDecode(new string(chars));
    result=(string)Invoke(new Func<string>(()=>{try{return json.Serialize(Api(json.Deserialize<Input>(body)));}catch(Exception e){return json.Serialize(new{error=e.Message});}}));mime="application/json";
   }else if(key=="route"&&auth&&req[0]=="POST"&&!test){
    var chars=new char[n];reader.ReadBlock(chars,0,n);
    BeginInvoke(new Action(()=>SafeRoute(Uri.UnescapeDataString(new string(chars)),alt)));result="ok";
   }else if(key=="ProfileFlow.ico"||key=="favicon.ico"){
    mime="image/x-icon";using(var input=typeof(Host).Assembly.GetManifestResourceStream("ProfileFlow.ico"))using(var ms=new MemoryStream()){input.CopyTo(ms);asset=ms.ToArray();}
   }else if(pages.Any(p=>key==p+".dc.html")){result=Read(key);mime="text/html";}
   else if(new[]{"_runtime/react.js","_runtime/react-dom.js","_runtime/support.js","bridge.js"}.Contains(key))result=Read(key);
   else return;
   var bytes=asset??Encoding.UTF8.GetBytes(result);
   var head=Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nContent-Type: "+mime+"; charset=utf-8\r\nContent-Length: "+bytes.Length+"\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Frame-Options: DENY\r\nContent-Security-Policy: default-src 'self'; script-src 'self' 'unsafe-eval' 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data:; object-src 'none'; base-uri 'none'\r\nConnection: close\r\n\r\n");
   stream.Write(head,0,head.Length);stream.Write(bytes,0,bytes.Length);
  }catch(Exception ex){Debug.WriteLine(ex);}
 }
 [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
 static bool AltHeld(){return GetAsyncKeyState(0x12)<0;}
 void SafeRoute(string arg,bool alt=false){try{Route(arg,false,alt);}catch(Exception e){MessageBox.Show(e.Message,"ProfileFlow");}}
 void Start(string arg){
  var handle=Handle;
  test=arg=="--fixture"||arg=="--fixture-stdio";
  if(!test&&File.Exists(file))d=json.Deserialize<Data>(File.ReadAllText(file));
  if(arg!="--fixture-stdio"){
  var server=new TcpListener(IPAddress.Loopback,0);server.Start();
  baseURL="http://127.0.0.1:"+((IPEndPoint)server.LocalEndpoint).Port;
  new Thread(()=>{while(true){var c=server.AcceptTcpClient();ThreadPool.QueueUserWorkItem(_=>Serve(c));}}){IsBackground=true}.Start();
  }
  if(test){
   ps=new List<Profile>{new Profile{id="work",visible=true,initial="W",browser="Chrome",name="Work",color="#2F63D0",orig="Default",account=""},new Profile{id="personal",visible=true,initial="P",browser="Edge",name="Personal",color="#C2410C",orig="Profile 1",account=""}};
   requests["test"]=new Link("https://halcyon.slack.com/archives/demo/weekly");
   if(arg=="--fixture-stdio")return;
   File.WriteAllText("fixture.txt",baseURL+token);return;
  }
  ps=Browsers.Scan(d);
  if(String.IsNullOrEmpty(d.fallback)&&ps.Count>0)d.fallback=(ps.FirstOrDefault(p=>p.visible)??ps[0]).id;
  Text=BrokerCaption(new Uri(baseURL));
  File.WriteAllText(Path.Combine(dir,"endpoint"),baseURL+token);
  ShowInTaskbar=false;
  Expire();tray=new NotifyIcon();RefreshTray();tray.Visible=d.menubar;windows.Visibility(d.menubar);
  SystemEvents.UserPreferenceChanged+=PreferencesChanged;
  tray.MouseClick+=(s,e)=>{if(e.Button==MouseButtons.Left&&d.fullTray)ShowPage("Rules");else ShowPage("MenuBar");};
  Application.ApplicationExit+=(s,e)=>{SystemEvents.UserPreferenceChanged-=PreferencesChanged;windows.Release();tray.Dispose();if(glyph!=null)glyph.Dispose();};
  Bind();SafeRoute(arg,altAtStart);
 }
 // Windows grants foreground rights to the URL handler, not the resident tray process.
 // Locate the hidden form without exposing the private endpoint token in its caption.
 static string BrokerCaption(Uri endpoint){return "ProfileFlow broker "+endpoint.Port;}
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr FindWindow(string cls,string title);
 [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window,out int pid);
 [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int pid);
 static void ForwardActivation(Uri endpoint){
  int pid;
  var window=FindWindow(null,BrokerCaption(endpoint));
  if(window==IntPtr.Zero||GetWindowThreadProcessId(window,out pid)==0||pid<=0)return;
  try{
   using(var broker=Process.GetProcessById(pid))
    if(String.Equals(broker.MainModule.FileName,Application.ExecutablePath,StringComparison.OrdinalIgnoreCase))
     AllowSetForegroundWindow(pid);
  }catch(ArgumentException){}catch(InvalidOperationException){}catch(System.ComponentModel.Win32Exception){}
 }
 [STAThread] static int Main(string[] args){
  try{
   bool alt=AltHeld();
   string arg=args.Length==0?"":args[0];
   if(arg=="--fixture-stdio"){
    Console.SetIn(new StreamReader(Console.OpenStandardInput(),Encoding.UTF8));Console.SetOut(new StreamWriter(Console.OpenStandardOutput(),new UTF8Encoding(false)){AutoFlush=true});
    var h=new Host();h.Start(arg);
    string line;
    while((line=Console.ReadLine())!=null){
     try{Console.WriteLine(json.Serialize(h.Api(json.Deserialize<Input>(line))));}
     catch(Exception e){Console.WriteLine(json.Serialize(new{error=e.Message}));}
    }
    return 0;
   }
   if(arg=="--fixture"){new Host().Start(arg);Application.Run();return 0;}
   Directory.CreateDirectory(dir);
   bool first;
   using(var singleton=new Mutex(true,@"Local\ProfileFlow-"+Environment.UserName,out first)){
    if(!first){
     for(int i=0;i<20;i++)try{
      var addr=new Uri(File.ReadAllText(Path.Combine(dir,"endpoint"))+"route");if(addr.Host!="127.0.0.1")return 1;
      if(arg!="--tray")ForwardActivation(addr);
      using(var client=new WebClient()){client.Proxy=null;if(alt)client.Headers.Add("X-ProfileFlow-Alt","1");client.Headers.Add("X-ProfileFlow","app");client.UploadString(addr,Uri.EscapeDataString(arg));}return 0;
     }catch{Thread.Sleep(100);}
     return 1;
    }
    new Host{altAtStart=alt}.Start(arg);Application.Run();
   }
   return 0;
  }catch(Exception e){if(args.Contains("--fixture")||args.Contains("--fixture-stdio"))File.WriteAllText("error.txt",e.ToString());else MessageBox.Show(e.Message,"ProfileFlow");return 1;}
 }
}



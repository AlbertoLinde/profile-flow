using System;
using System.IO;
using System.Linq;
using System.Net;
using System.Collections.Generic;
using System.Web.Script.Serialization;
using System.Diagnostics;
using System.Text.RegularExpressions;
using Map=System.Collections.Generic.Dictionary<string,object>;
class Profile {
 public string id,name,orig,browser,account,color,initial;
 public bool visible;
 public int order;
 [ScriptIgnore] public string exe;
}
class Rule {
 public string id,pattern,type,profileID,origin;
 public bool on=true;
}
class Data {
 public List<Rule> rules=new List<Rule>();
 public Dictionary<string,Profile> profiles=new Dictionary<string,Profile>();
 public string pause,last,fallback,appearance="system";
 public long until;
 public bool onboard,alt=true,menubar=true,fullTray,login;
 public int unknown,scope;
 public Dictionary<string,string> scopes=new Dictionary<string,string>();
 public Dictionary<string,string> keys=new Dictionary<string,string>{{"clip","Ctrl+Alt+L"},{"pause","Ctrl+Alt+P"},{"rules","Ctrl+Alt+R"}};
}
class Link {
 public string url,host,domain,path,exact,prefix,scope,suggest;
 public int sel;
 public bool missing;
 static HashSet<string> suffixes;
 public static string Domain(string h){
  IPAddress ip;if(IPAddress.TryParse(h.Trim('[',']'),out ip))return h;
  if(suffixes==null) suffixes=new HashSet<string>(Host.Read("suffixes").Split(new[]{'\n','\r'},StringSplitOptions.RemoveEmptyEntries));
  var a=h.Split('.');
  for(int i=0;i<a.Length-1;i++){
   var part=String.Join(".",a.Skip(i));
   if(suffixes.Contains("!"+part))return part;
   if(suffixes.Contains(part)||suffixes.Contains("*."+String.Join(".",a.Skip(i+1))))return String.Join(".",a.Skip(Math.Max(0,i-1)));
  }
  return String.Join(".",a.Skip(Math.Max(0,a.Length-2)));
 }
 public Link(string s){
  Uri u;
  if(!Uri.TryCreate(s,UriKind.Absolute,out u)||!(u.Scheme=="http"||u.Scheme=="https")||s.Any(c=>c<=' '||c=='"')||!s.Contains("://")||s.Contains("\\")||String.IsNullOrEmpty(u.Host))throw new Exception("Use an HTTP or HTTPS link.");
  url=s; exact=s.Split('#')[0];host=Regex.Replace(u.IdnHost.ToLowerInvariant().TrimEnd('.'),@"^www\.","");
  domain=Domain(host);
  // .NET Framework Uri decodes %2F in AbsolutePath. Preserve segment boundaries.
  path=Regex.Match(s,@"^[a-zA-Z]+://[^/?#]*(/[^?#]*)?").Groups[1].Value;
  if(path=="")path="/";
  prefix=host+"/"+(path.Length>1?path.TrimStart('/').Split('/')[0]+"/":"")+"*";
  scope=domain!=host&&!new[]{"www","m","app","mail","docs","api","support","web","login","help"}.Contains(host.Split('.')[0])?"subdomain":"domain";
 }
 int Score(Rule r){
  if(!r.on||String.IsNullOrEmpty(r.pattern))return -1;
  string p=r.pattern;
  if(r.type=="exact")return p==exact?Int32.MaxValue:-1;
  if(r.type=="domain"&&(host==p||host.EndsWith("."+p,StringComparison.Ordinal)))return 1;
  if(r.type=="subdomain"&&host==p)return 2;
  if(r.type=="path"&&p.StartsWith(host+"/",StringComparison.Ordinal)&&(host+path).StartsWith(p.TrimEnd('*'),StringComparison.Ordinal))return 3+p.TrimEnd('*').Length;
  return -1;
 }
 public Rule Match(IEnumerable<Rule> rules){
#if SWIFT_ENGINE
  return SwiftMatch.Best(url,rules);
#else
  return rules.Where(r=>Score(r)>=0).OrderByDescending(Score).FirstOrDefault();
#endif
 }
 public string Target(Data d,List<Profile> ps,bool force){
  var vis=ps.Where(p=>p.visible).ToList();
  var fb=ps.FirstOrDefault(p=>p.id==d.fallback)??vis.FirstOrDefault()??ps.FirstOrDefault();
  var best=Match(d.rules);
  string prev;
  if(d.scope>0)scope=new[]{"","domain","subdomain","path","exact"}[d.scope];
  else if(d.scopes.TryGetValue(domain,out prev))scope=prev;
  suggest=d.rules.Where(r=>r.on&&vis.Any(p=>p.id==r.profileID)&&Domain(Regex.Replace(r.pattern,@"^https?://","").Split('/')[0])==domain).GroupBy(r=>r.profileID).OrderByDescending(g=>g.Count()).Select(g=>g.Key).FirstOrDefault();
  sel=Math.Max(0,vis.FindIndex(p=>p.id==(suggest??d.last)));
  if(d.pause!=null)return fb==null?null:fb.id;
  if(force)return null;
  if(best!=null){missing=!vis.Any(p=>p.id==best.profileID);if(!missing)return best.profileID;if(d.unknown!=3)return null;}
  if((d.unknown==1||d.unknown==3)&&fb!=null)return fb.id;
  return d.unknown==2&&vis.Any(p=>p.id==d.last)?d.last:null;
 }
}
class Browsers {
 static string local=Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
 static string[] colors={"#2F63D0","#C2410C","#15803D","#7C3AED","#52525B","#71717A","#0F766E"};
 public static string Find(string rel){
  foreach(string root in new[]{Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),local}){
   var f=Path.Combine(root,rel);if(File.Exists(f))return f;
  }return null;
 }
 public static List<Profile> Scan(Data d){
  var list=new List<Profile>();
  foreach(string[] row in new[]{
   new[]{"Chrome",@"Google\Chrome","chrome.exe"},new[]{"Edge",@"Microsoft\Edge","msedge.exe"},new[]{"Brave",@"BraveSoftware\Brave-Browser","brave.exe"},new[]{"Vivaldi","Vivaldi","vivaldi.exe"},new[]{"Chromium","Chromium","chrome.exe"},new[]{"Firefox","Mozilla Firefox","firefox.exe"}}){
   string exe=Find(row[1]+(row[0]=="Firefox"?@"\":@"\Application\")+row[2]);if(exe==null)continue;
   Action<string,string,string> add=(key,name,acct)=>{
    if(String.IsNullOrWhiteSpace(key)||key.Contains("\"")||key.Contains("\\")||key.Contains("/")||key.StartsWith("-")||key.Any(Char.IsControl))return;
    var id=row[0]+"|"+key;
    Profile prev;d.profiles.TryGetValue(id,out prev);
    var n=prev!=null&&!String.IsNullOrWhiteSpace(prev.name)?prev.name:String.IsNullOrWhiteSpace(name)?key:name;
    list.Add(new Profile{id=id,name=n,browser=row[0],orig=key,account=acct??"",initial=n.Substring(0,1).ToUpper(),color=prev==null?colors[list.Count%colors.Length]:prev.color,exe=exe,visible=prev==null?!Regex.IsMatch(n,"test|guest",RegexOptions.IgnoreCase):prev.visible,order=prev==null?10000+list.Count:prev.order});
   };
   try{
    if(row[0]=="Firefox"){
     var ini=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),@"Mozilla\Firefox\profiles.ini");
     foreach(string section in File.ReadAllText(ini).Split('[').Where(x=>x.StartsWith("Profile")))add(Regex.Match(section,@"(?m)^Name=(.+)").Groups[1].Value.Trim(),null,"");
    }else{
     var dir=Path.Combine(local,row[1],"User Data");
     var obj=new JavaScriptSerializer{MaxJsonLength=32000000}.Deserialize<Map>(File.ReadAllText(Path.Combine(dir,"Local State")));
     foreach(var pair in (Map)((Map)obj["profile"])["info_cache"]){
      var v=(Map)pair.Value; if(Directory.Exists(Path.Combine(dir,pair.Key)))add(pair.Key,v.ContainsKey("name")?(string)v["name"]:null,v.ContainsKey("user_name")?(string)v["user_name"]:null);
     }
    }
   }catch(Exception e){Debug.WriteLine(e.Message);}
   if(!list.Any(p=>p.browser==row[0]))add(row[0]=="Firefox"?"Default browser profile":"Default",row[0],"");
  }
  return list.OrderBy(p=>p.order).ToList();
 }
 [System.Runtime.InteropServices.DllImport("user32.dll")]
 static extern bool AllowSetForegroundWindow(int pid);
 public static void Open(Profile p,Link link){
  if(p==null||!File.Exists(p.exe)) throw new Exception("Profile no longer found");
  var args=p.browser=="Firefox"?(p.orig=="Default browser profile"?"":"-P \""+p.orig+"\" "):"--profile-directory=\""+p.orig+"\" ";
  if(link!=null)args+="\""+link.url+"\"";else args+=p.browser=="Firefox"?"-new-window about:blank":"--new-window";
  // A browser may hand off to an existing profile window. Let it select and
  // restore that window instead of activating an arbitrary window by process name.
  using(var browser=Process.Start(new ProcessStartInfo(p.exe,args){UseShellExecute=false}))
   if(browser!=null)AllowSetForegroundWindow(browser.Id);
 }
}


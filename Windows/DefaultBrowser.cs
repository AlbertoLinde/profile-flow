using System;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;
using Microsoft.Win32;

internal static class DefaultBrowser {
 [ComImport,Guid("4e530b0a-e611-4c77-a3ac-9031d022281b"),InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
 interface IApplicationAssociationRegistration {
  void QueryCurrentDefault([MarshalAs(UnmanagedType.LPWStr)]string query,int type,int level,
      [MarshalAs(UnmanagedType.LPWStr)]out string program);
 }
 [DllImport("shlwapi.dll",CharSet=CharSet.Unicode)]
 static extern int AssocQueryString(uint flags,uint type,string association,string verb,StringBuilder output,ref uint length);
 static bool IsOurs(string program) {
  return String.Equals(program,"ProfileFlow.URL",StringComparison.OrdinalIgnoreCase)||
   String.Equals(program,@"Applications\ProfileFlow.exe",StringComparison.OrdinalIgnoreCase);
 }
 public static bool Handles(string scheme) {
  // Query the effective association, including Windows 11 protected defaults.
  IApplicationAssociationRegistration association=null;
  try {
   association=(IApplicationAssociationRegistration)Activator.CreateInstance(
      Type.GetTypeFromCLSID(new Guid("591209c7-767b-42b2-9fba-44ee4615f2c7")));
   string progId;
   association.QueryCurrentDefault(scheme,1,1,out progId); // AT_URLPROTOCOL, AL_EFFECTIVE
   if(!String.IsNullOrEmpty(progId))return IsOurs(progId);
  }catch(COMException){} catch(UnauthorizedAccessException){}
  finally{if(association!=null)Marshal.ReleaseComObject(association);}
  uint length=32768;
  var exe=new StringBuilder((int)length);
  if(AssocQueryString(0x1000,2,scheme,"open",exe,ref length)==0)
    return String.Equals(exe.ToString(),Application.ExecutablePath,StringComparison.OrdinalIgnoreCase);
  try{
   return IsOurs(Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\"+scheme+@"\UserChoice","ProgId","") as string);
  }catch(System.Security.SecurityException){return false;}catch(UnauthorizedAccessException){return false;}
 }
}

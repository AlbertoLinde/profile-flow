// Compile an isolated matcher harness from the same cases used by XCTest.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os')
const {execFileSync}=require('node:child_process')
const suite=fs.readFileSync(path.join(__dirname,'../Tests/RouterTests.swift'),'utf8')
const rows=[...suite.matchAll(/Rule\(pattern: "(.+?)", type: \.(\w+), profileID: "(\w+)"(, enabled: false)?\)/g)]
const rules=rows.map(([,p,t,id,off])=>'new Rule{pattern="'+p+'",type="'+t+'",profileID="'+id+'",on='+!off+'}')
const urls=[...suite.matchAll(/check\("(.+?)", ("[A-Za-z]+"|nil)\)/g)].map(([,url,val])=>'Check("'+url+'",'+val.replace('nil','null')+');')
if(urls.length<44||rules.length!==6)throw Error('Missing fixtures')
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'ProfileFlowTests-'))
try{
 const routing = `
 var d=new Data{unknown=3,fallback="personal"};
 var ps=new System.Collections.Generic.List<Profile>{
    new Profile{id="personal",visible=true},new Profile{id="work",visible=true}};
 var link=new Link("https://example.org/a");
 if(link.Target(d,ps,false)!="personal"||link.Target(d,ps,true)!=null)throw new Exception("Unmatched link");
 d.rules.Add(new Rule{type="domain",pattern="example.org",profileID="work"});
 if(link.Target(d,ps,false)!="work"||link.Target(d,ps,true)!=null)throw new Exception("Matched link");
 ps[1].visible=false;
 if(link.Target(d,ps,false)!="personal")throw new Exception("Hidden profile");
 d.pause="manual";
 if(link.Target(d,ps,true)!="personal")throw new Exception("Paused");
 `
 const code='using System;using System.IO;using System.Linq;class Host{public static string Read(string s){return File.ReadAllText(@"'+path.resolve(__dirname,'../Engine/public_suffix_list.dat')+'");} static Rule[] rules={'+rules.join(",")+'}; static void Check(string url,string value){foreach(var all in new[]{rules,rules.Reverse().ToArray()}){var got=new Link(url).Match(all);if((got==null?null:got.profileID)!=value)throw new Exception(url);}}static void Main(){'+routing+urls.join('\n')+'if(Link.Domain("docs.a.github.io")!="a.github.io"||Link.Domain("b.a.co.uk")!="a.co.uk"||Link.Domain("x.y.z.ck")!="y.z.ck"||Link.Domain("test.www.ck")!="www.ck")throw new Exception("Suffix handling");}}'
 fs.writeFileSync(path.join(temp,'Cases.cs'),code)
 execFileSync(path.join(process.env.SystemRoot,'Microsoft.NET/Framework64/v4.0.30319/csc.exe'),['/nologo','/warn:0','/r:System.Web.Extensions.dll','Cases.cs',path.join(__dirname,'Engine.cs')],{cwd:temp,stdio:'inherit'})
 execFileSync(path.join(temp,'Cases.exe'),[],{cwd:temp,stdio:'inherit'})
 console.log(2*urls.length+' matcher and 4 suffix assertions passed.')
}finally{
 for(const name of ['Cases.cs','Cases.exe']){
   const file=path.join(temp,name)
   if(fs.existsSync(file))fs.unlinkSync(file)
 }
 fs.rmdirSync(temp)
}

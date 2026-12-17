// Run after building the Windows host. Fixtures never access real profiles, launch browsers or change settings.
const assert=require("node:assert/strict");
const {spawnSync}=require("node:child_process");
const path=require("node:path");
const state={action:"state",id:"test"};
const rule={id:"rule1",type:"path",pattern:"halcyon.slack.com/archives/*",profileID:"work",on:true,origin:"Learned Dec 17"};
const steps=[
 [state,s=>{assert.equal(s.link.domain,"slack.com");assert.equal(s.d.fullTray,false)}],
 [{action:"pause",mode:"1h"}],
 [state,s=>assert(s.d.pause==="1h"&&s.d.until>Date.now())],
 [{action:"pause",mode:null}],
 [{action:"open",id:"test",profile:"work",rules:[rule]}],
 [state,s=>{assert.equal(s.d.last,"work");assert.deepEqual(s.d.rules,[rule]);assert.equal(s.d.pause,null)}],
 [{action:"reopen",profile:"personal",value:"update"}],
 [state,s=>assert.equal(s.d.rules[0].profileID,"personal")],
 [{action:"undo",value:"rule1"}],
 [state,s=>assert.equal(s.d.rules.length,0)],
 [{action:"profiles",profiles:[{id:"personal",name:"Diseño",visible:true},{id:"work",name:"Work",visible:false}]}],
 [state,s=>{assert.equal(s.ps[0].name,"Diseño");assert.equal(s.ps[1].visible,false)}],
 [{action:"rules",rules:[{...rule,pattern:"https://WWW.Example.com/proj%2Fname/*?k=v"}]}],
 [state,s=>assert.equal(s.d.rules[0].pattern,"example.com/proj%2Fname/*")],
 [{action:"rules",rules:[{...rule,pattern:"file:///etc",type:"exact"}]},s=>assert.ok(s.error)],
 [{action:"keys",key:"clip",value:"Ctrl+Shift+P"}],
 [{action:"keys",key:"clip",value:"Ctrl+Alt+R"},s=>assert.match(s.error,/Already used/)],
 [{action:"keys",key:"clip",value:"A"},s=>assert.ok(s.error)],
 [{action:"keys",key:"clip",value:"Ctrl+F12"},s=>assert.ok(s.error)],
 [state,s=>assert.equal(s.d.keys.clip,"Ctrl+Shift+P")],
 [{action:"keys",key:"clip",value:"Alt+F8"}],
 [state,s=>assert.equal(s.d.keys.clip,"Alt+F8")],
 [{action:"keys",key:"clip",value:"Ctrl+Shift+P"}],
 [{action:"prefs",appearance:"dark",unknown:2,scope:1,fallback:"personal",fullTray:true,menubar:true,login:false,alt:true}],
 [state,s=>{assert.equal(s.d.keys.clip,"Ctrl+Shift+P");assert.equal(s.d.fullTray,true);assert.equal(s.d.appearance,"dark");assert.equal(s.d.rules.length,1)}],
 [{action:"release",id:"test"}],
 [state,s=>assert.equal(s.link,null)]
];
const proc=spawnSync(path.resolve(process.argv[2]||"ProfileFlow.exe"),["--fixture-stdio"],{encoding:"utf8",input:steps.map(([step])=>JSON.stringify(step)).join("\n")+"\n",timeout:10000});
if(proc.error)throw proc.error;
assert.equal(proc.status,0);
const rows=proc.stdout.trim().split(/\r?\n/).map(x=>JSON.parse(x));
assert.equal(rows.length,steps.length);
steps.forEach(([,check],i)=>check?check(rows[i]):assert.equal(rows[i],true));
console.log(steps.length+" host requests passed.");

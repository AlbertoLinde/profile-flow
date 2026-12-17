// Connect the supplied artboards to the resident Windows client.
// Only the local process owns browser paths, launch requests and saved state.
window.PF = (() => {
  const page = location.pathname.split('/').pop().split('.')[0];
  const id = new URLSearchParams(location.search).get('id');
  function api(action, values = {}, onError = alert) {
    const req = new XMLHttpRequest();
    req.open('POST','api',false);
    req.setRequestHeader('X-ProfileFlow','app');
    req.send(encodeURIComponent(JSON.stringify({action,...values})));
    const result = JSON.parse(req.responseText);
    if (result && result.error) { onError(result.error); return false; }
    return result;
  }
  const state = api('state',{id}), d = state.d, link = state.link;

  // Let Windows identify only this app window, independently of other Edge tabs.
  if(state.desktop){
    const title='ProfileFlow · '+document.title;
    const key=crypto.randomUUID().replaceAll('-','');
    document.title='ProfileFlow '+key;
    let attempts=0;
    function bindWindow(){
      if(api('window',{key,value:page})||++attempts>=12)document.title=title;
      else setTimeout(bindWindow,100);
    }
    window.addEventListener('load',()=>setTimeout(bindWindow,50),{once:true});
  }
  function partial(){
    return state.http!==state.https?'ProfileFlow · '+(state.http?'HTTP':'HTTPS')+' only':'';
  }
  function refreshStatus(value){
    const next=value||api('status');
    if(!next)return;
    Object.assign(state,{http:next.http,https:next.https,isDefault:next.isDefault});
    if(!component)return;
    if(page==='Onboarding')component.setState({isDefault:next.isDefault});
    else if(page==='Settings')component.forceUpdate();
  }
  let watch;
  function makeDefault(){
    if(!api('default'))return;
    clearInterval(watch);
    const stop=Date.now()+90000;
    watch=setInterval(()=>{
      refreshStatus();
      if(Date.now()>stop||state.isDefault)clearInterval(watch);
    },1000);
  }
  if(page==='Settings'||page==='Onboarding'){
    document.addEventListener('visibilitychange',()=>{if(!document.hidden)refreshStatus()});
    window.addEventListener('pageshow',()=>refreshStatus());
  }
  const visible = state.ps.filter(p=>p.visible);
  const profiles = ['Picker','MenuBar'].includes(page) ? visible : state.ps;
  const missing = {name:'Profile no longer found',color:'#71717A',browser:'',initial:'?'};
  const go = name => {
    if(['MenuBar','Onboarding','Picker'].includes(page)&&api('page',{value:name}))window.close();
    else location.assign(name+'.dc.html');
  };
  const dark = () => d.appearance === 'dark' || (d.appearance === 'system' && matchMedia('(prefers-color-scheme:dark)').matches);
  const off = () => Object.fromEntries(profiles.filter(p=>!p.visible).map(p=>[p.id,true]));
  let component, timer, saved, manual = false, picked = false, dragged;
  if (page==='Picker' && (!link || !profiles.length)) { location.replace('Profiles.dc.html'); return; }
  const settings = () => ({
    tab:'general', appearance:d.appearance, open:null, hov:null, rec:null, exported:false,
    sel:{unknown:d.unknown,scope:d.scope,fallback:Math.max(0,profiles.findIndex(p=>p.id===d.fallback))},
    tog:{alt:d.alt,login:d.login,menubar:d.menubar,fullTray:!!d.fullTray}
  });
  const scopes = () => [
    {id:'domain',label:'Domain',pattern:link.domain,desc:'All of '+link.domain},
    {id:'subdomain',label:'Subdomain',pattern:link.host,desc:'This workspace only'},
    {id:'path',label:'Path',pattern:link.prefix,desc:'Pages under /'+(link.path.split('/')[1]||'')},
    {id:'exact',label:'Exact URL',pattern:link.exact,desc:'This link only'}
  ];
  function rows(){
    return d.rules.map(r=>{
      const host=r.pattern.replace(/^https?:\/\//i,'').split('/')[0];
      const favs={'github.com':'#24292F','slack.com':'#3F1D45','linear.app':'#4B53B8','figma.com':'#2C2C2C','youtube.com':'#C00000'};
      return {...r, profile:profiles.findIndex(p=>p.id===r.profileID),fav:host[0].toUpperCase(),
        favBg:favs[host]||favs[host.split('.').slice(-2).join('.')]||'#52525B'};
    });
  }
  function finish() {
    clearTimeout(timer);
    if (page==='Picker') api('release',{id});
    window.close();
    if (page==='Picker') setTimeout(()=>location.replace('Rules.dc.html'),150);
  }
  function fade() {
    clearTimeout(timer);
    timer=setTimeout(()=>{
      if(document.querySelector('section:hover')) fade();
      else finish();
    },1200);
  }
  function pick(c,i,remember) {
    if(picked||!profiles[i])return;
    const scope=scopes().find(s=>s.id===c.s().scope);
    const rule={id:crypto.randomUUID(),type:scope.id,pattern:scope.pattern,profileID:profiles[i].id,on:true,
      origin:'Learned '+new Date().toLocaleDateString('en-US',{month:'short',day:'numeric'})};
    if(!api('open',{id,profile:profiles[i].id,rules:remember?[rule]:null,scopeName:manual?scope.id:null}))return;
    saved=remember?rule.id:null;
    picked=true;c.setState({sel:i,phase:'done',once:!remember});fade();
  }
  function undo(c){
    if(!saved)return finish();
    clearTimeout(timer);
    if(api('undo',{value:saved})){saved=null;picked=false;c.setState({phase:'pick'});}
  }
  function commit(c,patch) {
    const s={...c.s(),...patch};
    if('rules' in patch){
      const rules=s.rules.map(r=>{
        r.id ||= crypto.randomUUID();
        r.profileID=profiles[r.profile]?.id||r.profileID;
        let {id,pattern,type,profileID,origin,on}=r;
        if(type==='exact'&&!/^https?:\/\//i.test(pattern))pattern='https://'+pattern;
        if(type==='path'&&!pattern.endsWith('*'))pattern=pattern.replace(/\/?$/,'/*');
        return {id,pattern,type,profileID,origin,on};
      });
      // Merge concurrent picker creations into a window opened before the new rule.
      const current=api('state').d.rules;
      const previous=new Map(d.rules.map(r=>[r.id,r]));
      const updates=new Map(rules.map(r=>[r.id,r]));
      const merged=rules.filter(r=>!previous.has(r.id));
      for(const row of current){
        if(!previous.has(row.id))merged.push(row);
        else if(updates.has(row.id)){
          const before=previous.get(row.id), after=updates.get(row.id);
          for(const k of Object.keys(after))if(before[k]!==after[k])row[k]=after[k];
          merged.push(row);
        }
      }
      if(!api('rules',{rules:merged}))return false;
      d.rules=api('state').d.rules; patch.rules=rows();
    }
    if(patch.toast) {clearTimeout(timer); timer=setTimeout(()=>c.setState({toast:null}),5000);}
    if('routing' in patch||'pause' in patch){
      d.pause='routing' in patch?(patch.routing?null:'1h'):patch.pause;
      if(!api('pause',{mode:d.pause}))return false;
      d.until=api('state').d.until;
    }
    if(patch.profiles){
      for(const p of patch.profiles)p.initial=(p.name||p.orig).slice(0,1).toUpperCase();
      if(!api('profiles',{profiles:patch.profiles}))return false;
      state.ps=patch.profiles;
    }
    if(patch.off)api('profiles',{profiles:profiles.map(p=>({...p,visible:!patch.off[p.id]}))});
    if(patch.step===4){api('onboard');timer=setTimeout(()=>d.menubar?finish():go('Rules'),2000);}
    if(page==='Settings'&&(patch.sel||patch.tog||patch.appearance)){
      const prefs={...s.tog,...s.sel,appearance:s.appearance,fallback:profiles[s.sel.fallback]?.id||''};
      if(!api('prefs',prefs))return false;
      Object.assign(d,prefs);
    }
    if(page==='Picker'&&patch.scope)manual=true;
    return true;
  }
  const defaultClip='Ctrl+Alt+L';
  function saveClip(c,value){
    const reject=clipMessage=>c.setState({clipMessage,clipError:true,rec:null});
    if(!api('keys',{key:'clip',value},reject))return;
    d.keys.clip=value;
    c.setState({rec:null,clipMessage:'Shortcut saved. Click the keys to change it.',clipError:false});
  }
  function render(c,v) {
    component=c;v.finish=finish;
    const s=c.s();
    v.visibleCount=String(visible.length);
    if(page==='Onboarding'&&s.step===0){
      const listening=s.rec==='clip';
      Object.assign(v,{
        chordClass:'chord'+(dark()?' night':'')+(listening?' listening':''),
        caps:d.keys.clip.split('+').map((name,i)=>({name,delay:(0.25+i*0.135)+'s'})),
        clipLabel:'Change shortcut for copied links, '+d.keys.clip,
        recordClip:()=>c.setState({rec:listening?null:'clip',clipMessage:'',clipError:false}),
        stopClip:()=>{if(c.s().rec)c.setState({rec:null,clipMessage:''})},
        resetClip:()=>saveClip(c,defaultClip),
        resetVisibility:d.keys.clip===defaultClip?'hidden':'visible',
        clipHint:s.clipMessage||(listening?'Press a shortcut with Ctrl or Alt. Esc to cancel.':'Click the keys to change your shortcut.'),
        clipColor:s.clipMessage&&!s.clipError?v.t.greenText:v.t.accentText
      });
    }
    if(page==='MenuBar'){
      const last=state.last;
      v.hasLast=!!last;
      v.lastURL=last?last.host+last.path:'';
      v.lastLetter=v.lastURL[0]?.toUpperCase()||'';
      v.elapsed=state.minutes ? state.minutes+' min ago':'just now';
      if(!s.pause)v.statusText='Routing on · '+d.rules.length+' rules';
      else if(s.pause==='1h')v.statusText='Paused until '+new Date(d.until).toLocaleTimeString([],{hour:'2-digit',minute:'2-digit'});
      v.profiles.forEach((p,i)=>{
        p.shortcut=i<9?'Ctrl+'+(i+1):'';
        p.launch=()=>{if(api('new',{profile:p.id}))finish();};
      });
      v.reopen.forEach(p=>p.pick=()=>{
        let value=confirm('Update the matching rule if one exists?')?'update':'';
        if(api('reopen',{profile:p.id,value}))finish();
      });
      v.exit=()=>{api('quit');finish();};
    }
    if(page==='Profiles'){
      const on=!d.pause;
      Object.assign(v,{ruleCount:String(d.rules.length),visibleCount:String(s.profiles.filter(p=>p.visible).length),
        routing:on,routeDot:on?v.t.green:v.t.amber,routeText:on?'Routing on':'Routing paused',
        routeSw:on?v.t.accent:v.t.swOff,routeJustify:on?'flex-end':'flex-start',
        toggleRouting:()=>c.setState({routing:!!d.pause}),
        rescan:()=>{c.setState({scan:'scanning'});setTimeout(()=>{
          if(api('scan'))c.setState({profiles:api('state').ps,scan:'done'});
        },60);}
      });
    }
    if(page==='Picker'){
      Object.assign(v,{afterOpen:s.once?"":"Next time this opens instantly.",host:link.host,path:link.path,letter:link.domain[0].toUpperCase(),
        source:link.missing?'Profile no longer found':'From Windows · No rule for this site yet',
        range:'1–'+Math.min(9,profiles.length)});
      v.rows.forEach((r,i)=>{if(i>8)r.key='–';});
    }
    if(page==='Settings'){
      if(s.tab==='general'){
        let r=v.groups[0].rows[0];
        r.act=makeDefault;
        if(!state.isDefault){
          r.label=partial()||"ProfileFlow isn't your default browser";
          r.desc=partial()?'Choose ProfileFlow for '+(state.http?'HTTPS':'HTTP')+' in Windows Settings.':'Choose ProfileFlow for HTTP and HTTPS in Windows Settings.';
          r.button='Make Default';r.statusColor=v.t.amber;r.warn=1;r.ok=0;r.btnFg='#FFFFFF';r.btnBg=v.t.accent;
        }
      } else if(s.tab==='rules'){
        let [imp,exp]=v.groups[0].rows;
        imp.act=()=>{if(api('import')){d.rules=api('state').d.rules;c.setState({exported:false});}};
        exp.act=()=>{if(api('export'))c.setState({exported:true});};
        v.groups[1].rows[0].act=()=>{
          if(confirm('Delete all rules? Profiles are kept. This cannot be undone.')&&api('rules',{rules:[]})){
            d.rules=[];c.setState({exported:false});
          }
        };
      }
    }
    return v;
  }
  document.addEventListener('click',e=>{
    const a=e.target.closest('a[href]');
    if(page==='MenuBar'&&a){e.preventDefault();go(a.getAttribute('href').split('.')[0]);}
  });
  window.addEventListener('keydown',e=>{
    if(!component)return;
    const c=component,s=c.s(),k=e.key,cmd=e.ctrlKey;
    if(page==='Picker'){
      if(k==='Escape'){e.preventDefault();finish();return;}
      if(picked)return;
      if(k===' '){c.setState({remember:!s.remember});}
      else if(k==='Tab'){
        const all=scopes();
        c.setState({scope:all[(all.findIndex(x=>x.id===s.scope)+(e.shiftKey?3:1))%4].id});
      }else if(k==='Enter')pick(c,s.sel,!cmd&&s.remember);
      else if(/^[1-9]$/.test(k))pick(c,Number(k)-1,s.remember);
      else if(k==='ArrowUp'||k==='ArrowDown'){
        let sel=(s.sel+(k==='ArrowDown'?1:-1)+profiles.length)%profiles.length;
        c.setState({sel});document.querySelectorAll('section button')[sel]?.scrollIntoView({block:'nearest'});
      }else return;
    }else if((page==='Settings'||page==='Onboarding')&&s.rec){
      if(k==='Escape'||k==='Tab'){
        c.setState({rec:null,clipMessage:''});
        if(k==='Tab')return;
      }else if(!e.repeat&&!['Control','Alt','Shift','Meta'].includes(k)){
        const key=/^Digit\d$/.test(e.code)?e.code.slice(-1):k.toUpperCase();
        if(!e.metaKey&&/^(?:[A-Z0-9]|F(?:[1-9]|10|11))$/.test(key)&&(cmd||e.altKey)){
          const value=[cmd?'Ctrl':'',e.altKey?'Alt':'',e.shiftKey?'Shift':'',key].filter(Boolean).join('+');
          if(page==='Onboarding')saveClip(c,value);
          else {
            if(api('keys',{key:s.rec,value}))d.keys[s.rec]=value;
            c.setState({rec:null});
          }
        }else if(page==='Onboarding')c.setState({clipError:true,clipMessage:'Use Ctrl or Alt with a letter, number or F1–F11. Esc cancels.'});
      }
    }else if(page==='Rules'){
      if(s.sheet){
        if(k==='Escape')c.setState({sheet:null});
        else if(k==='Enter'&&!c.original().saveDisabled)c.original().saveSheet();
        else return;
      }else if(cmd&&k==='f')document.querySelector('input[type=search]')?.focus();
      else if(cmd&&k==='n')c.original().openAdd();
      else if(k==='Delete'&&e.target.closest('pf-tr')){
        let i=s.rules.findIndex(r=>r.id===e.target.closest('pf-tr').dataset.id);if(i>=0)c.del(i);
      }else if(cmd&&k==='z'&&s.toast)c.original().undo();
      else return;
    }else if(page==='MenuBar'&&cmd){
      if(/^[1-9]$/.test(k))render(c,c.original()).profiles[Number(k)-1]?.launch();
      else if(k==='q'){api('quit');finish();}
      else if(['r','p',','].includes(k))go(({r:'Rules',p:'Profiles',',':'Settings'})[k]);
      else return;
    }else return;
    e.preventDefault();e.stopPropagation();
  },true);
  document.addEventListener('dragstart',e=>{
    const row=e.target.closest('[data-profile]');
    if(row){dragged=row.dataset.profile;e.dataTransfer.setData('text/plain',dragged);}
  });
  document.addEventListener('dragover',e=>{if(dragged)e.preventDefault();});
  document.addEventListener('drop',e=>{
    if(!dragged||page!=='Profiles')return;
    e.preventDefault();
    let list=component.s().profiles.slice(), from=list.findIndex(p=>p.id===dragged),
        to=list.findIndex(p=>p.id===e.target.closest('[data-profile]')?.dataset.profile);
    if(from>=0&&to>=0&&list[from].visible&&list[to].visible){
      list.splice(to,0,list.splice(from,1)[0]);component.setState({profiles:list});
    }
    dragged=null;
  });
  if(page==='Picker'&&id!=='test')window.addEventListener('pagehide',()=>{
    fetch('api',{method:'POST',headers:{'X-ProfileFlow':'app'},body:encodeURIComponent(JSON.stringify({action:'release',id})),keepalive:true}).catch(()=>{});
  });
  window.addEventListener('focus',()=>{
    if(!component||page==='Picker')return;
    let next=api('state');
    if(page==='Onboarding'||page==='Settings'){d.keys=next.d.keys;refreshStatus(next);component.forceUpdate();return;}
    if(page==='Rules'&&component.s().sheet)return;
    if(['Rules','Profiles','MenuBar'].includes(page)&&
       (JSON.stringify(next.d)!==JSON.stringify(d)||JSON.stringify(next.ps)!==JSON.stringify(state.ps))){
      location.reload();return;
    }
    component.forceUpdate();
  });
  matchMedia('(prefers-color-scheme:dark)').addEventListener('change',()=>component?.forceUpdate());
  return {api,makeDefault,partial,state,d,link,profiles,missing,go,dark,off,settings,scopes,rows,pick,undo,commit,render};
})();


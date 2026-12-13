function csvRows(text){
  const lines=[]
  let line=[],cell='',quoted=false
  text=text.replace(/^\uFEFF/,'')
  for(let i=0;i<=text.length;i++){
    const c=text[i]??'\n'
    if(c==='"'){
      if(quoted&&text[i+1]==='"'){cell+='"';i++}
      else quoted=!quoted
    }else if(!quoted&&(c===','||c==='\n'||c==='\r')){
      line.push(cell.trim());cell=''
      if(c!==','){if(line.some(Boolean))lines.push(line);line=[]}
    }else cell+=c
  }
  if(quoted)throw Error('Incomplete quoted CSV field.')
  const header=lines.shift()||[]
  if(!header.some(k=>['Species','Name','Species estimate'].includes(k)))throw Error('Choose a GO Reader inventory CSV.')
  return lines.map(vals=>{
    if(vals.length!==header.length)throw Error('CSV row length does not match the header.')
    const x=Object.fromEntries(header.map((k,i)=>[k,vals[i]]))
    return {species:x.Species||x.Name||x['Species estimate']||x['Display name (OCR)']||'',cp:x.CP||'',
      iv:[x.Attack||'',x.Defense||'',x.HP||''],traits:[x.Traits||x.Flags,x.Tags].filter(Boolean).join(', '),
      variant:x.Variant||'',form:x.Form||'',moves:x.Moves||'',photo:x.Photo||x['Source page']||'',
      check:x.Verification??(x['Scan ID']?'Historical grid estimate. Confirm identity, tags and IVs.':x.Group?'Sample only. Verify tags and coverage.':'Verify species, favorite and trade tags.')}
  })
}
function record(x){
  if(!Array.isArray(x.stats)||x.stats.length!==3||!x.session||!Number.isInteger(x.number))throw Error('Choose appraisal JSON files.')
  return {species:x.name||'',cp:x.cp||'',iv:x.stats,traits:[x.favorite?'Favorite':'',x.traits].filter(Boolean).join(', '),
    form:'',variant:'',moves:'',photo:'Appraisals/'+x.session+'/'+String(x.number).padStart(5,'0')+'.jpg',
    check:'Raw capture. Confirm unique copy, tags and IVs.'}
}
function exportCSV(rows){
  const quote=v=>'"'+String(v??'').replace(/^\s*[=+@-]/,"'$&").replaceAll('"','""')+'"'
  return '\uFEFF'+[['Species','CP','Attack','Defense','HP','Traits','Form','Variant','Moves','Verification','Photo','Dex','Region','Family','Decision','Reason','Perfect finals','Battle','Lucky Dex','Mirror watchlist'],
    ...rows.map(r=>[r.species,r.cp,...r.iv,r.traits,r.form,r.variant,r.moves,r.check,r.photo,r.id,r.region,r.family,r.action,r.reason,r.coverage,r.hits.join(' / '),r.luckyStatus,r.watched?'Yes':''])]
    .map(line=>line.map(quote).join(',')).join('\r\n')
}
function startReview(){
  const el=id=>document.getElementById(id),engine=reviewer(reference)
  const escape=s=>String(s??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
  let data=initial.flatMap(csvRows),rows=[],family='',page=0,adding=false,dirty=false,editing=-1
  const action=el('action'),region=el('region'),search=el('search')
  for(const area of [...new Set(Object.values(reference.dex).map(d=>d.region)),'Unknown'])region.add(new Option(area,area))
  let prefs={registered:[],missing:[],watch:[],local:[],minIV:41,spares:2,raids:true,complete:false,pvp:false}
  const lists=['watch','registered','missing','local']
  const switches=['complete','pvp','raids']
  const numbers=['minIV','spares']
  const showPrefs=()=>{
    for(const k of lists)el(k).value=prefs[k].map(id=>reference.dex[id].name).join(', ')
    for(const k of switches)el(k).checked=prefs[k]
    for(const k of numbers)el(k).value=prefs[k]
  }
  function parseList(text){
    const result=new Set()
    for(const item of text.split(/[,;\n]/).map(v=>v.trim()).filter(Boolean)){
      const id=engine.dexNumber(item)
      if(!id)throw Error('Unrecognized entry • '+item)
      result.add(id)
    }
    return [...result]
  }
  function applyPrefs(){
    try{
      const next={}
      for(const k of switches)next[k]=el(k).checked
      for(const k of numbers){
        const field=el(k)
        if(!field.value||!field.checkValidity())throw Error('Use whole numbers from 1 to 45 for IVs and 0 to 20 for spares.')
        next[k]=Number(field.value)
      }
      for(const k of lists)next[k]=parseList(el(k).value)
      if(next.complete&&!next.registered.length)throw Error('Enter your full registered list before enabling complete mode.')
      if(next.registered.some(id=>next.missing.includes(id)))throw Error('An entry appears in both Lucky lists. Resolve the conflict first.')
      prefs=next
      showPrefs();refresh()
      el('profileStatus').textContent='Applied • '+prefs.registered.length+' registered, '+prefs.missing.length+' marked missing, '+prefs.watch.length+' watched.'
      return true
    }catch(err){el('profileStatus').textContent=err.message;return false}
  }
  showPrefs()
  el('apply').onclick=applyPrefs
  el('profileSave').onclick=()=>{
    if(!applyPrefs())return
    const link=document.createElement('a')
    link.href=URL.createObjectURL(new Blob([JSON.stringify(prefs)],{type:'application/json'}))
    link.download='GO Reader preferences.json';link.click();setTimeout(()=>URL.revokeObjectURL(link.href),5000)
  }
  el('profileLoad').onclick=()=>el('profile').click()
  el('profile').onchange=async e=>{
    try{
      const obj=JSON.parse(await e.target.files[0].text())
      if(!lists.every(k=>Array.isArray(obj[k])&&obj[k].every(id=>Number.isInteger(id)&&reference.dex[id]))||
        switches.some(k=>typeof obj[k]!=='boolean')||numbers.some(k=>!Number.isInteger(obj[k])))throw Error('Choose a GO Reader preferences file.')
      for(const k of lists)el(k).value=obj[k].join(',')
      for(const k of switches)el(k).checked=obj[k]
      for(const k of numbers)el(k).value=obj[k]
      applyPrefs()
    }catch(err){el('profileStatus').textContent=err.message}
    finally{e.target.value=''}
  }
  const matches=[...new Set(capturedDex.map(engine.dexNumber).filter(Boolean))].sort((a,b)=>a-b)
  if(capturedDex.length){
    el('settings').open=true;el('suggestions').hidden=false
    el('matches').innerHTML=matches.map(id=>'<label><input type="checkbox" value="'+id+'"> #'+id+' '+escape(reference.dex[id].name)+'</label>').join('')||'No matches. Enter species manually.'
    for(const [button,target] of [['accept','registered'],['wanted','missing']])el(button).onclick=()=>{
      const checked=[...el('matches').querySelectorAll(':checked')]
      if(!checked.length)return
      el(target).value=[el(target).value,...checked.map(c=>c.value)].filter(Boolean).join(', ')
      if(applyPrefs())checked.forEach(c=>c.checked=false)
    }
  }
  function refresh(){
    rows=engine.analyze(data,prefs)
    const counts=new Map()
    for(const r of rows)counts.set(r.action,1+(counts.get(r.action)||0))
    el('counts').innerHTML='<span>'+rows.length+' scanned rows</span>'+[...counts].map(([k,v])=>'<span>'+v+' · '+k+'</span>').join('')
    const pending=rows.filter(r=>r.action!=='Repeat'&&!r.reserved&&r.issue).length
    el('scope').textContent=rows.length?pending+' need verification. Suggestions use only the loaded rows. No game changes.':'Open a scan to compare evolution families across regions.'
    el('source').textContent='National Pokédex order · Attack / Defense / HP · Battle snapshot '+reference.date.slice(0,10)+(dirty?' · Save full review CSV to retain changes.':'')
    draw()
  }
  function draw(){
    const query=search.value.trim().toLowerCase()
    const visible=rows.filter(r=>(!family||r.family===family)&&(!region.value||r.region===region.value)&&
      (action.value==='Needs verification'?r.issue&&!r.reserved&&r.action!=='Repeat':action.value?r.action===action.value:!r.reserved&&r.action!=='Repeat')&&
      [r.label,r.species,r.id,r.cp,r.traits,r.variant,r.form,...r.tags].join(' ').toLowerCase().includes(query))
    const pages=Math.max(1,Math.ceil(visible.length/50))
    page=Math.min(page,pages-1)
    el('summary').textContent=visible.length+' shown'
    el('page').textContent=(page+1)+' of '+pages
    el('prev').disabled=!page;el('next').disabled=page+1===pages
    el('family').textContent=family?'Showing the full family across regions. Clear filters to return.':''
    el('list').innerHTML=visible.slice(page*50,page*50+50).map(r=>{
      const link=/^(Appraisals\/[a-zA-Z0-9-]+\/\d+|Pages\/[a-zA-Z0-9-]+)\.jpg$/.test(r.photo)?'<a target="_blank" href="'+r.photo+'">Image</a>':''
      return '<article data-result="'+r.action+'"><div><small>'+r.region+' · #'+String(r.id||'?').padStart(4,'0')+'</small><strong>'+escape(r.species)+'</strong> · CP '+escape(r.cp)+'<small>'+escape([...new Set([...r.flags,...r.tags,r.form,r.variant,r.watched?'Mirror watchlist':'',r.luckyStatus&&r.luckyStatus!=='Unknown'?'Lucky Dex '+r.luckyStatus:''])].filter(Boolean).join(' · '))+'</small></div><div><strong>'+(r.total===null?'Unknown':(r.total/45*100).toFixed(1)+'%')+'</strong><small>'+escape(r.iv.join(' / '))+'</small>'+link+'</div><div><b>'+r.action+'</b><br>'+escape(r.reason)+'<small>'+escape([r.issue!==r.reason?r.issue:'',r.coverage&&!r.reason.includes(r.coverage)?'Perfect finals · '+r.coverage:'',...r.hits].filter(Boolean).join(' • '))+'</small></div><div><button data-edit="'+r.index+'">Edit</button>'+(r.id?'<button data-family="'+r.family+'">Family</button>':'')+'</div></article>'
    }).join('')||'<p>No matching rows.</p>'
  }
  function clear(){family=search.value=region.value=action.value='';page=0}
  el('reset').onclick=()=>{clear();draw()}
  for(const field of [search,action,region])field.oninput=()=>{page=0;draw()}
  for(const [id,delta] of [['prev',-1],['next',1]])el(id).onclick=()=>{page+=delta;draw();window.scrollTo(0,0)}
  const form=el('fields')
  el('list').onclick=e=>{
    const {family:id,edit}=e.target.dataset
    if(id){clear();family=id;draw();window.scrollTo(0,0)}
    if(edit!==undefined){
      editing=Number(edit)
      const x=data[editing]
      for(const name of ['species','cp','traits','form','variant','moves'])form.elements[name].value=x[name]
      for(const [i,k] of ['a','d','h'].entries())form.elements[k].value=x.iv[i]
      el('repeat').textContent=x.traits.split(/[,;|]/).some(f=>f.trim().toLowerCase()==='repeat')?'Restore row':'Mark repeat'
      el('warning').textContent=x.check
      el('editor').showModal()
    }
  }
  el('repeat').onclick=()=>{
    const x=data[editing]
    const flags=x.traits.split(/[,;|]/).filter(Boolean)
    x.traits=(flags.some(f=>f.trim().toLowerCase()==='repeat')?flags.filter(f=>f.trim().toLowerCase()!=='repeat'):[...flags,'Repeat']).join(', ')
    dirty=true;el('editor').close();refresh()
  }
  el('cancel').onclick=()=>el('editor').close()
  form.onsubmit=e=>{
    e.preventDefault()
    const {a,d,h,...fields}=Object.fromEntries(new FormData(form))
    Object.assign(data[editing],fields,{iv:[a,d,h],check:''})
    dirty=true;el('editor').close();refresh()
  }
  for(const id of ['load','add'])el(id).onclick=()=>{
    if(id==='load'&&dirty&&!confirm('Replace this unsaved view? Save the full CSV first to retain edits.'))return
    adding=id==='add';el('files').click()
  }
  el('files').onchange=async e=>{
    try{
      const next=[]
      for(const f of e.target.files){
        const text=await f.text()
        if(f.name.toLowerCase().endsWith('.json'))next.push(record(JSON.parse(text)))
        else next.push(...csvRows(text))
      }
      if(!next.length)throw Error('No rows found.')
      const seen=new Set(adding?data.map(x=>x.photo).filter(Boolean):[])
      for(const x of next){
        if(x.photo.startsWith('Appraisals/')&&seen.has(x.photo))throw Error('Repeated appraisal image. Load each batch once.')
        if(x.photo)seen.add(x.photo)
      }
      data=adding?data.concat(next):next
      dirty=adding;clear();el('message').textContent='';refresh()
    }catch(err){el('message').textContent=err.message}
    finally{e.target.value=''}
  }
  for(const id of ['save','shortlist'])el(id).onclick=()=>{
    const link=document.createElement('a')
    const chosen=id==='save'?rows:rows.filter(r=>r.action==='Cleanup candidate')
    link.href=URL.createObjectURL(new Blob([exportCSV(chosen)],{type:'text/csv;charset=utf-8'}))
    link.download=id==='save'?'Family review.csv':'All cleanup candidates.csv'
    link.click();setTimeout(()=>URL.revokeObjectURL(link.href),5000)
  }
  refresh()
}
if(typeof document!=='undefined')startReview()

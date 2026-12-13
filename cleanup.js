// All decisions use the complete input. Region and search filters apply afterwards.
function reviewer(db) {
  const {dex, forms, levels}=db
  const norm=s=>String(s??'').normalize('NFD').toLowerCase().replace(/♀/g,'f').replace(/♂/g,'m').replace(/[^a-z0-9]/g,'')
  const lookup=new Map(), base=new Map(), parents=new Map()
  for(const [key,p] of Object.entries(forms)){
    if(!dex[p.dex]) continue
    lookup.set(norm(key),key)
    lookup.set(norm(p.name),key)
    if(!key.includes('_')) base.set(p.dex,key)
    const suffix=key.split('_').slice(1).join(' ')
    if(suffix) lookup.set(norm(suffix+dex[p.dex].name),key)
    for(const child of p.next) if(forms[child]) parents.set(child,key)
  }
  for(const [id,p] of Object.entries(dex)){
    const k=base.get(+id)||'dex'+id
    lookup.set(id,k)
    if(!lookup.has(norm(p.name)))lookup.set(norm(p.name),k)
  }
  const children=k=>(forms[k]?.next||[]).filter(n=>forms[n]&&n!==k)
  function tree(k,seen=new Set()){
    if(!seen.has(k)){
      seen.add(k)
      for(const child of children(k)) tree(child,seen)
    }
    return [...seen]
  }
  function root(k){
    const seen=new Set()
    while(parents.has(k)&&!seen.has(k)){seen.add(k);k=parents.get(k)}
    return k
  }
  const label=k=>forms[k]?.name||dex[k.slice(3)]?.name||'Unknown'
  const cache=new Map()
  function product([a,d,h],iv,cap){
    a+=iv[0];d+=iv[1];h+=iv[2]
    const factor=a*Math.sqrt(d*h)/10
    let lo=0,hi=levels.length
    while(lo<hi){
      const m=(lo+hi)>>1
      if(Math.floor(factor*levels[m]**2)<=cap)lo=m+1
      else hi=m
    }
    const c=levels[lo-1]
    return a*d*c*c*Math.max(10,Math.floor(h*c))
  }
  function ivRank(k,iv,cap){
    const key=k+'/'+cap, stats=forms[k].stats
    if(!cache.has(key)){
      const list=[]
      for(let i=0;i<4096;i++)list.push(product(stats,[i>>8,(i>>4)&15,i&15],cap))
      cache.set(key,list.sort((a,b)=>b-a))
    }
    const value=product(stats,iv,cap),list=cache.get(key)
    let lo=0,hi=list.length
    while(lo<hi){const m=(lo+hi)>>1;if(list[m]>value)lo=m+1;else hi=m}
    return lo+1
  }
  function battle(r,pvp,raids){
    const hits=[]
    for(const k of r.path){
      const p=forms[k]
      if(!p)continue
      const ranks=r.has('Shadow')?p.shadow:p.ranks
      if(pvp)for(const [i,cap] of [1500,2500].entries()){
        if(+r.cp>cap||!ranks[i]||ranks[i]>150)continue
        const rank=ivRank(k,r.iv,cap)
        if(rank<=100)hits.push(label(k)+' '+(i?'Ultra':'Great')+' League #'+ranks[i]+', IV rank '+rank)
      }
      if(pvp&&r.total>=44&&ranks[2]&&ranks[2]<=100)hits.push(label(k)+' Master League #'+ranks[2])
      if(raids&&r.iv[0]>=14&&r.total>=41&&p.raid?.length)hits.push(label(k)+' raid potential '+p.raid.join(' / '))
    }
    return hits
  }
  function prepare(x,index,local){
    const species=x.species.trim(), key=lookup.get(norm(species))||''
    const id=forms[key]?.dex||Number(key.slice(3))||0, d=dex[id]
    const flags=x.traits.split(/[,;|]/).map(t=>t.trim()).filter(Boolean)
    const has=t=>flags.some(f=>norm(f)===norm(t))
    const reserved=has('Trade')||has('Remote Trade')
    const form=(x.form||'').trim().toLowerCase()
    const tags=[...(d?.tags||[])]
    let ambiguous=false
    if(d?.regional&&!local.has(id)&&!has('Local'))tags.push('Regional')
    for(const t of ['Shiny','Background','Costume','Shadow','Purified','Dynamax','Gigantamax','Regional','Event','Ultra Beast','Legendary','Mythical']){
      if(has(t)&&!tags.includes(t))tags.push(t)
    }
    const valid=x.iv.length===3&&x.iv.every(n=>/^([0-9]|1[0-5])$/.test(String(n)))
    const iv=valid?x.iv.map(Number):[], total=valid?iv.reduce((a,b)=>a+b,0):null
    const path=key?tree(key):[], finals=path.filter(k=>!children(k).length)
    const variant=(x.variant||'').trim().toLowerCase()
    const special=tags.length>0||!!variant||[327,664,665,666].includes(id)
    const design=[...tags].filter(t=>!['Legendary','Mythical','Ultra Beast'].includes(t)).sort().join('/')
    const group=JSON.stringify([root(key),form,design,variant])
    const locked=has('Perfect')||flags.includes('4*')||total===45
    const zero=has('Zero')||total===0
    const knownMoves=(x.moves||'').split(/[,;|]/).map(norm).filter(Boolean)
    const elite=forms[key]?.elite.filter(m=>knownMoves.includes(norm(m)))||[]
    if(id===327&&!form)ambiguous=true
    if([664,665,666].includes(id)&&form){ambiguous=false;tags.push('Pattern')}
    const issue=!key?'Verify species or nickname.':x.check?'Verify capture and tags. '+x.check:
      !forms[key]?'Check form or evolution availability.':ambiguous?'Check regional form.':
      !valid||!Number.isInteger(+x.cp)||+x.cp<10?'Verify CP and all three IVs.':
      ((locked&&total!==45)||(zero&&total!==0))?'Resolve conflicting IVs.':
      (has('Background')||has('Costume')||has('Event'))&&!variant?'Identify the exact design and evolution options.':''
    return {...x,index,key,id,label:label(key),region:d?.region||'Unknown',family:d?.family||'unknown',
      group,form,variant,flags,tags,has,elite,iv:valid?iv:x.iv,total,path,finals,special,locked,zero,issue,reserved,
      eligible:has('Tradable')&&!has('Lucky')&&!has('Traded')&&!has('Shadow'),
      action:'',reason:'',hits:[],coverage:''}
  }
  function dexNumber(value){
    const text=String(value).trim()
    if(/^#?\d+$/.test(text)){
      const id=Number(text.replace('#',''))
      return dex[id]?id:0
    }
    const k=lookup.get(norm(text))
    return forms[k]?.dex||Number(k?.slice(3))||0
  }
  function analyze(data,options={}){
    const {pvp=false,registered=[],missing=[],watch=[],complete=false,local=[],minIV=41,spares=2,raids=true}=options
    const known=new Set(registered),wanted=new Set(missing),targets=new Set(watch)
    const home=new Set(local)
    const all=data.map((x,i)=>prepare(x,i,home))
    const rows=all.filter(r=>!r.has('Repeat'))
    for(const r of all)if(r.has('Repeat')){r.action='Repeat';r.reason='Duplicate capture excluded from family counts.'}
    const groupBy=(items,fn)=>{
      const groups=new Map()
      for(const r of items){const key=fn(r);if(!groups.has(key))groups.set(key,[]);groups.get(key).push(r)}
      return groups
    }
    function mark(r,action,reason){if(!r.action)Object.assign(r,{action,reason})}
    const countKey=(r,k)=>JSON.stringify([k,r.form,r.has('Shadow'),r.has('Purified')])
    for(const r of rows)if(r.id&&r.has('Lucky')&&!r.check)known.add(r.id)
    const perfects=groupBy(rows.filter(r=>r.locked&&!r.issue&&!r.reserved),r=>countKey(r,r.key))
    for(const r of rows){
      r.luckyStatus=!r.id?'Unknown':known.has(r.id)?'Registered':complete||wanted.has(r.id)?'Missing':'Unknown'
      r.watched=targets.has(r.id)
      if(r.reserved)mark(r,'Trade tagged','Already set aside. Excluded from review.')
      if(r.locked)mark(r,'Keep','Perfect IVs. Keep every copy.')
      if(r.zero)mark(r,'Keep','Zero IVs.')
      if(r.has('Favorite')||r.has('Favourite'))mark(r,'Keep','Favorite.')
      if(['Rare','PvP','Raid','Legacy','Special move','Best Buddy','XXL','XXS','Keep'].some(r.has))
        mark(r,'Keep','Protected by collection, move or battle flag.')
      if(r.elite.length)mark(r,'Keep','Special move · '+r.elite.join(', ').replaceAll('_',' ')+'.')
      if(r.has('Lucky')&&(!children(r.key).length||r.has('No evolution')))
        mark(r,'Keep','Lucky with no available evolution. Preserve for future evolutions.')
      if(r.issue){mark(r,'Review',r.issue);continue}
      r.hits=battle(r,pvp,raids)
      const counts=r.finals.map(k=>perfects.get(countKey(r,k))?.length||0)
      r.coverage=r.finals.map((k,i)=>label(k)+' × '+counts[i]).join(', ')
      r.covered=counts.length>0&&counts.every(n=>n>0)
      r.multiple=r.covered&&counts.every(n=>n>=2)
    }
    const valid=rows.filter(r=>!r.issue&&!r.reserved)
    for(const list of groupBy(valid,r=>r.group+'|'+r.key).values()){
      const best=Math.max(...list.map(r=>r.total))
      for(const r of list){
        r.best=best
        if(!r.special&&r.covered){
          const why='Perfect coverage • '+r.coverage+'.'
          if(!r.multiple&&r.total===44&&r.hits.length)mark(r,'Battle review',why+' Check this 98% battle option.')
          else mark(r,'Cleanup candidate',why+' No extra ordinary copy needed.')
        }else if(r.total===best&&best>=minIV)mark(r,'Keep','Highest measured IV meets your cutoff for this species and variant.')
        else if(r.hits.length)mark(r,'Battle review','Check battle potential before cleanup.')
      }
    }
    // Allocate distinct individuals to each reachable stage before reserving trades.
    const specialGroups=new Set(rows.filter(r=>r.special).map(r=>r.group))
    for(const list of groupBy(rows.filter(r=>r.key&&specialGroups.has(r.group)),r=>r.group).values()){
      const pool=list.filter(r=>!r.reserved&&!r.issue)
      const used=new Set()
      const stages=tree(root(list[0].key))
      const take=(stage,exact)=>{
        const candidates=pool.filter(r=>!used.has(r)&&
          (exact?r.key===stage:r.path.includes(stage)&&!r.has('No evolution')&&!r.action))
        candidates.sort((a,b)=>Number(!!b.action)-Number(!!a.action)||b.total-a.total||a.index-b.index)
        if(!candidates.length)return false
        const pick=candidates[0]
        used.add(pick)
        mark(pick,'Keep',(exact?'Stage keeper for ':'Reserve for ')+label(stage)+'.')
        return true
      }
      const missing=stages.filter(k=>!take(k,true))
      for(const k of missing.sort((a,b)=>tree(b).length-tree(a).length))take(k,false)
      const tagged=list.filter(r=>r.reserved&&r.eligible&&!r.issue).length
      let need=Math.max(0,spares-tagged)
      const extras=pool.filter(r=>!used.has(r)&&!r.action).sort((a,b)=>b.total-a.total)
      for(const r of extras)if(need&&r.eligible){mark(r,'Trade reserve','Extra eligible copy for this family variant.');need--}
      for(const r of extras){
        if(need||list.some(s=>s.issue)||r.has('Mythical')||r.tags.includes('Mythical'))
          mark(r,'Review','Check trade eligibility, stage availability and exact variant.')
        else mark(r,'Cleanup candidate','Stage slots and requested trade spares accounted for. Check exact variant.')
      }
    }
    for(const r of valid){
      if(r.special)mark(r,'Review','Check special variant and family.')
      else if(r.has('Check form'))mark(r,'Review','Verify form before cleanup.')
      else if(r.has('Lucky'))mark(r,'Review','Check evolution plans for this Lucky copy.')
      else mark(r,'Cleanup candidate',r.total<minIV?'Below your IV cutoff. No ordinary trade reserve.':'Higher IV copy recorded for this species and form.')
    }
    // Only redirect copies that would otherwise appear on the cleanup list.
    for(const r of rows){
      if(r.action!=='Cleanup candidate'||r.has('Traded')||r.has('Lucky')||r.has('Shadow')||
         r.has('Untradable')||r.has('Not tradable')||r.tags.includes('Mythical'))continue
      const reasons=[]
      if(r.watched||r.has('New release')||r.has('Mirror'))reasons.push('Mirror trade watchlist')
      if(r.luckyStatus==='Missing')reasons.push('Missing Lucky entry for '+r.label)
      if(reasons.length){
        r.action='Mirror review'
        r.reason=reasons.join(' · ')+'. '+(r.eligible?'Consider a mirror trade.':'Verify trade eligibility first.')
      }
    }
    return all.sort((a,b)=>(a.id||9999)-(b.id||9999)||b.total-a.total||a.index-b.index)
  }
  return {analyze,ivRank,lookup,tree,dexNumber}
}

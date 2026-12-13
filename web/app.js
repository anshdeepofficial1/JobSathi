'use strict';
const byId = id => document.getElementById(id);
let live = [], savedView = false, cache = false, busy = false;
function read(key, fallback) { try {return JSON.parse(localStorage.getItem(key)) ?? fallback;} catch {return fallback;} }
function write(key, value) {try {localStorage.setItem(key, JSON.stringify(value));return true;} catch {return false;}}
let saved = read('olive.saved', {});
let stored = read('olive.cache', null);
function element(tag, text, className) {const n = document.createElement(tag); if(text) n.textContent=text; if(className) n.className=className; return n;}
function safeUrl(value) {try {const u = new URL(value);return u.protocol==='https:' && !u.username && !u.password ? u.href : null;}catch{return null;}}
function render() {
  const query=byId('search').value.trim().toLowerCase(), sector=byId('sector').value;
  const items=(savedView ? Object.values(saved) : live).filter(j => (sector==='All'||j.sector===sector) && [j.title,j.source,j.location,j.summary].join(' ').toLowerCase().includes(query));
  byId('heading').textContent=savedView?'Saved opportunities':'Explore opportunities';
  byId('count').textContent=items.length+' listings';
  byId('jobs').replaceChildren();
  if(!items.length) byId('jobs').append(element('p',busy?'Fetching listings…':'No matching listings. Adjust the filters or refresh.'));
  for(const j of items) {
    const url=safeUrl(j.url); if(!url) continue;
    const card=element('article','','job');
    card.append(element('p',j.sector+' · '+j.source,'meta'),element('h3',j.title));
    if(j.location) card.append(element('p',j.location,'meta'));
    if(cache||savedView) card.append(element('p','Current status unconfirmed · verify source','meta'));
    if(j.summary) {const detail=element('details');detail.append(element('summary','Listing details'),element('p',j.summary));card.append(detail);}
    const actions=element('div','','job-actions');
    const link=element('a','View source');link.href=url;link.target='_blank';link.rel='noopener noreferrer';
    const button=element('button',saved[j.url]?'Unsave':'Save');button.type='button';
    button.addEventListener('click',()=>{if(saved[j.url])delete saved[j.url];else saved[j.url]=j;if(!write('olive.saved',saved))byId('status').textContent='Could not save to this browser; changes are temporary.';render();});
    actions.append(link,button);card.append(actions);byId('jobs').append(card);
  }
}
function sources(data) {
  byId('sources').replaceChildren(...(data||[]).map(s=>element('span',s.name+' · '+(s.available?s.listings+' listings':'unavailable'),'source')));
}
async function refresh() {
  if(busy)return;
  busy=true;byId('refresh').disabled=true;byId('status').textContent='Checking live sources…';render();
  try {
    const r=await fetch('/api/jobs',{signal:AbortSignal.timeout(20000)});
    const data=await r.json();sources(data.sources);
    if(!r.ok||!Array.isArray(data.jobs))throw new Error('Sources unavailable');
    const unavailable=data.sources.filter(s=>!s.available).length;
    live=data.jobs;cache=false;stored=data;write('olive.cache',data);
    byId('status').textContent='Last checked '+new Date(data.checkedAt).toLocaleString()+'. '+(unavailable?unavailable+' sources unavailable.':'All sources responded.');
  } catch {
    if(stored&&Array.isArray(stored.jobs)){live=stored.jobs;cache=true;byId('status').textContent='Live sources unavailable. Showing cached listings from '+new Date(stored.checkedAt).toLocaleString()+'.';}
    else {live=[];byId('status').textContent='Live sources are unavailable. Try again later.';}
  } finally {busy=false;byId('refresh').disabled=false;render();}
}
for(const id of ['search','sector']) byId(id).addEventListener('input',render);
for(const id of ['all','saved'])byId(id).addEventListener('click',()=>{savedView=id==='saved';byId('all').setAttribute('aria-pressed',String(!savedView));byId('saved').setAttribute('aria-pressed',String(savedView));render();});
byId('refresh').addEventListener('click',refresh);
if(stored&&Array.isArray(stored.jobs)){live=stored.jobs;cache=true;render();}
refresh();

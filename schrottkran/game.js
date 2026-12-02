import {jobs,materials,newRound,lift} from './puzzle.js';
import {draw,vehicle,W,H,position,animationTime} from './art.js';
const $=id=>document.getElementById(id);
const key='spielwiese.schrottkran.v1';
let saved=[];
try{const data=JSON.parse(localStorage.getItem(key));if(Array.isArray(data))saved=jobs.map((_,i)=>data[i]===true)}catch{}
const firstOpen=()=>{const i=jobs.findIndex((_,n)=>!saved[n]);return i<0?0:i};
let state=newRound(firstOpen()),history=[],anim=null,frame=0,lastFocus=null;
const canvas=$('yard'),ctx=canvas.getContext('2d');
const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
function paint(time){ctx.setTransform(canvas.width/W,0,0,canvas.height/H,0,0);draw(ctx,state,anim,time)}
function resize(){const d=Math.min(window.devicePixelRatio||1,2),b=canvas.getBoundingClientRect();canvas.width=Math.max(1,Math.round(b.width*d));canvas.height=Math.max(1,Math.round(b.height*d));paint(performance.now())}
new ResizeObserver(resize).observe(canvas);
function hide(){if($('overlay').hidden)return;$('overlay').hidden=true;document.querySelector('main').inert=false;lastFocus?.isConnected&&lastFocus.focus({preventScroll:true})}
function modal(markup){if($('overlay').hidden)lastFocus=document.activeElement;$('panel').innerHTML=markup;$('overlay').hidden=false;document.querySelector('main').inert=true;$('panel').focus()}
function start(i){hide();cancelAnimationFrame(frame);anim=null;state=newRound(i);history=[];sync();paint(performance.now())}
function sync(message){
 const job=jobs[state.index];$('location').textContent='Auftrag '+(state.index+1)+' / 5 · '+job.place;$('title').textContent=job.name;$('score').textContent=saved.filter(Boolean).length+' / 5';
 $('undo').disabled=!history.length||!!anim;$('restart').disabled=!!anim;$('garage').disabled=!!anim;$('help').disabled=!!anim;
 const hint=state.moves===0?(state.index===0?'Tippe links auf den goldenen Träger mit den drei roten Felgen.':'Wähle einen oberen Träger. Drei gleiche Felgen leeren Plätze in der Wanne.'):state.clears>(history.at(-1)?.clears??state.clears)?'Trio sortiert! Welche Farbe kannst du als Nächstes räumen?':'Drei gleiche Felgen verschwinden. Behalte die freien Plätze im Blick.';
 $('hint').textContent=message??hint;$('targets').replaceChildren();if(anim||state.status!=='play')return;
 job.stacks.forEach((column,c)=>{const r=state.rows[c];if(r>=column.length)return;const p=position(state.index,c,r),b=document.createElement('button');b.className='target';b.setAttribute('aria-label','Träger '+(c+1)+' anheben: '+Array.from(column[r],d=>materials[Number(d)]).join(', '));b.style.left=(p.x-p.w/2)/W*100+'%';b.style.top=(p.y-34)/H*100+'%';b.style.width=p.w/W*100+'%';b.style.height=50/H*100+'%';b.onclick=()=>move(c);$('targets').append(b)})
}
function move(c){if(anim||!$('overlay').hidden)return;const before=state,next=lift(before,c);if(!next)return;
 history.push(before);state=next;state.lastX=position(state.index,c,before.rows[c]).x;const start=performance.now();
 anim={start,from:before.lastX??position(state.index,0,0).x,before,column:c};sync('Magnet hebt den Träger …');
 function tick(now){if(!reduce&&now-start<animationTime){paint(now);frame=requestAnimationFrame(tick);return}anim=null;paint(now);if(state.status==='won'){saved[state.index]=true;try{localStorage.setItem(key,JSON.stringify(saved))}catch{}}
 sync();if(state.status==='full')full();else if(state.status==='won')won()}
 frame=requestAnimationFrame(tick)
}
function undo(){if(anim||!history.length)return;hide();state=history.pop();sync('Zug zurückgenommen.');paint(performance.now())}
function full(){modal('<span class="kicker">Bergung unterbrochen</span><h2 id="modalTitle">Wanne voll</h2><p>Beim letzten Hub blieb zu wenig Platz. Versuche eine andere Reihenfolge.</p><div class="row">'+(state.extra?'':'<button class="primary" id="reserve">Reservewanne +2</button>')+'<button id="backMove">Zug zurück</button><button id="retry">Neu starten</button></div>');
 if($('reserve'))$('reserve').onclick=()=>{state={...state,extra:true,status:'play'};hide();sync('Reservewanne geöffnet. Du hast zwei zusätzliche Plätze.');paint(performance.now())};$('backMove').onclick=undo;$('retry').onclick=()=>start(state.index)}
function thumb(id){const c=document.createElement('canvas');c.width=150;c.height=76;c.className='thumb';c.setAttribute('aria-hidden','true');vehicle(c.getContext('2d'),id,75,56,1);return c}
function won(){let last=state.index===jobs.length-1;modal('<span class="kicker">Bergung erfolgreich</span><h2 id="modalTitle">'+jobs[state.index].name+'</h2><p>In deiner Werkstatt geparkt. '+state.clears+' Trios sortiert.</p><div class="row"><button id="continue" class="primary">'+(last?'Zur Sammlung':'Nächster Auftrag')+'</button><button id="again">Erneut spielen</button></div>');$('modalTitle').before(thumb(state.index));$('continue').onclick=()=>last?garage():start(state.index+1);$('again').onclick=()=>start(state.index)}
function garage(){modal('<span class="kicker">Deine Sammlung</span><h2 id="modalTitle">Werkstatt</h2><ul id="list"></ul><div class="row"><button class="primary" id="close">Zum Schrottplatz</button></div><a href="../">Zur Spielwiese</a>');
 jobs.forEach((j,i)=>{const li=document.createElement('li'),open=i===0||saved[i-1]||saved[i];if(saved[i])li.append(thumb(i));const name=document.createElement('span');name.textContent=saved[i]?j.name:open?j.place:'Auftrag '+(i+1)+' · Gesperrt';if(!open)name.className='muted';li.append(name);if(open){const b=document.createElement('button');b.textContent=saved[i]?'Wiederholen':'Spielen';b.onclick=()=>start(i);li.append(b)}$('list').append(li)});$('close').onclick=()=>state.status==='won'?start(firstOpen()):hide()}
function help(){modal('<span class="kicker">Kransteuerung</span><h2 id="modalTitle">So birgst du Fahrzeuge</h2><p>Tippe auf den obersten Träger eines Stapels. Alle Felgen darauf rollen in die Wanne. Drei der gleichen Farbe werden sofort aussortiert.</p><p>Ist die Wanne nach einem Hub voll, stoppt der Kran. Räume alle Träger ab, um das Fahrzeug zu bergen. Die Reservewanne gibt dir einmal pro Versuch zwei weitere Plätze.</p><button id="close" class="primary">Weiterspielen</button>');$('close').onclick=hide}
$('undo').onclick=undo;$('restart').onclick=()=>start(state.index);$('help').onclick=help;$('garage').onclick=garage;
document.addEventListener('keydown',e=>{if(e.repeat)return;if(!$('overlay').hidden){if(e.key==='Escape')$('close')?.click();return}if(e.key>='1'&&e.key<='4')move(Number(e.key)-1)});
sync();resize();

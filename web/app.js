// Only in the installable version: offline use, install hint, version number.
{
const de=()=>{try{return localStorage.getItem('blobnetz-sprache')==='de'}catch{return false}};
const app=matchMedia('(display-mode: standalone)').matches||navigator.standalone===true;
const ios=/iPhone|iPad|iPod/.test(navigator.userAgent)||navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1;
const v=document.createElement('div');v.id='version';v.textContent='VERSION';document.body.append(v);
const nav=document.querySelector('#start .tasten');
if(ios&&!app){
  const p=document.createElement('p');p.id='alsapp';nav.append(p);
  const teilen='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 15V3M8 7l4-4 4 4M7 11H5v10h14V11h-2"/></svg>';
  const t=()=>{p.innerHTML=de()?`<b>Als App spielen:</b> Tippe in Safari auf Teilen ${teilen} und dann auf „Zum Home-Bildschirm“. Mach das am besten vor dem Spielen, die App speichert getrennt von Safari.`:`<b>Play it as an app:</b> In Safari, tap Share ${teilen}, then “Add to Home Screen”. Best do this before you play, the app saves separately from Safari.`};
  t();document.addEventListener('click',()=>setTimeout(t));
}
let frage=null;
addEventListener('beforeinstallprompt',e=>{
  e.preventDefault();frage=e;if(document.getElementById('installieren'))return;
  const b=document.createElement('button');b.id='installieren';b.style.gridColumn='1/-1';nav.append(b);
  const t=()=>{b.textContent=de()?'Als App installieren':'Install as an app'};t();document.addEventListener('click',()=>setTimeout(t));
  b.onclick=async()=>{frage?.prompt();await frage?.userChoice;frage=null;b.remove()};
});
navigator.storage?.persist?.().catch(()=>{});   // asks the browser not to clear saved games
if('serviceWorker' in navigator)navigator.serviceWorker.register('sw.js',{updateViaCache:'none'}).catch(()=>{});
}

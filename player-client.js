import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/+esm';
const SUPABASE_URL='https://yqctoazgjnlrnhlukfmj.supabase.co';
const SUPABASE_PUBLISHABLE_KEY='sb_publishable_38rlD_t6VQtDDNJsHVH7DA_I42_gyOF';
const supabase=createClient(SUPABASE_URL,SUPABASE_PUBLISHABLE_KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
const $=id=>document.getElementById(id), episodeId=new URLSearchParams(location.search).get('episode');
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
let currentEpisode=null,episodeList=[],speed=1,hlsInstance=null;
function escapeHtml(v){return String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));}
function showState(title,message,actions=''){$('state').innerHTML='<h2>'+escapeHtml(title)+'</h2><p>'+escapeHtml(message)+'</p>'+actions;$('state').hidden=false;}
function hideState(){$('state').hidden=true;}
function closeDrawers(){$('episodeDrawer').classList.remove('open');$('speedDrawer').classList.remove('open');}
function clearVideoSource(){
 if(hlsInstance){hlsInstance.destroy();hlsInstance=null;}
 $('video').pause();$('video').removeAttribute('src');$('video').load();
}
async function setVideoSource(url,autoplay){
 const video=$('video');
 if(hlsInstance){hlsInstance.destroy();hlsInstance=null;}
 if(url.toLowerCase().includes('.m3u8')){
  const Hls=window.Hls;
  if(Hls&&Hls.isSupported()){
   hlsInstance=new Hls({enableWorker:true,backBufferLength:30,maxBufferLength:30});
   hlsInstance.on(Hls.Events.ERROR,(_event,data)=>{
    if(data.fatal)showState('Video bağlantısı kesildi','Yayın akışı yüklenemedi. Bağlantını kontrol edip bölümü yeniden aç.');
   });
   hlsInstance.on(Hls.Events.MANIFEST_PARSED,async()=>{
    if(autoplay){try{await video.play();}catch(_){showState('Oynatmak için dokun','Tarayıcı otomatik oynatmayı engelledi. Videodaki oynat düğmesine dokun.');}}
   });
   hlsInstance.loadSource(url);hlsInstance.attachMedia(video);return;
  }
  if(!video.canPlayType('application/vnd.apple.mpegurl'))throw new Error('HLS playback is not supported by this browser');
 }
 video.src=url;
 if(autoplay){try{await video.play();}catch(_){showState('Oynatmak için dokun','Tarayıcı otomatik oynatmayı engelledi. Videodaki oynat düğmesine dokun.');}}
}
async function loadEpisode(id,autoplay=false){
 if(!uuid.test(id||'')){showState('Bölüm bulunamadı','Geçerli bir bölüm bağlantısı bulunamadı.','<a class="primary" href="./catalog.html">Kataloğa dön</a>');return;}
 showState('Bölüm hazırlanıyor','Güvenli oynatma bağlantısı alınıyor…');clearVideoSource();
 const {data:episode,error:episodeError}=await supabase.from('episodes').select('id,series_id,episode_number,title,synopsis,duration_seconds,status').eq('id',id).eq('status','published').maybeSingle();
 if(episodeError||!episode){showState('Bölüm açılamadı','Bölüm yayında değil veya erişilemiyor.','<a class="primary" href="./catalog.html">Kataloğa dön</a>');return;}
 const {data:series,error:seriesError}=await supabase.from('series').select('id,title,status').eq('id',episode.series_id).eq('status','published').maybeSingle();
 if(seriesError||!series){showState('Dizi bulunamadı','Bu bölümün bağlı olduğu dizi yayında değil.');return;}
 currentEpisode=episode;$('seriesTitle').textContent=series.title;$('bottomTitle').textContent=series.title;
 $('episodeTitle').textContent='BÖLÜM '+String(episode.episode_number).padStart(2,'0')+' · '+(episode.title||'');
 $('bottomMeta').textContent=episode.synopsis||'VizoraMax Short';
 const {data:sessionData,error:sessionError}=await supabase.auth.getSession();
 if(sessionError||!sessionData?.session){showState('İzlemek için giriş yap','Güvenli video bağlantısı yalnızca giriş yapmış ve e-posta adresini doğrulamış üyeler için açılır.','<a class="primary" href="./auth.html">Üye girişi</a> <a class="primary secondary" href="./catalog.html">Kataloğa dön</a>');return;}
 const {data:playback,error:playbackError}=await supabase.functions.invoke('get-playback-url',{body:{episode_id:episode.id}});
 if(playbackError||!playback?.playback_url){showState('Video henüz hazır değil','Güvenli oynatma servisi şu anda kullanılamıyor veya bu bölüm için doğrulanmış video yüklenmemiş. Sahte oynatma başlatılmadı.','<a class="primary" href="./catalog.html">Kataloğa dön</a>');return;}
 $('video').playbackRate=speed;hideState();
 try{await setVideoSource(playback.playback_url,autoplay);}catch(_){showState('Video açılamadı','Bu tarayıcı HLS yayınını desteklemiyor veya video bağlantısı yüklenemedi.');return;}
 const {data:rows}=await supabase.from('episodes').select('id,episode_number,title').eq('series_id',series.id).eq('status','published').order('episode_number',{ascending:true});
 episodeList=rows||[];renderEpisodes();
}
function renderEpisodes(){
 $('episodeList').innerHTML=episodeList.map(e=>'<button class="episode-row '+(e.id===currentEpisode?.id?'active':'')+'" data-episode="'+escapeHtml(e.id)+'"><span><b>BÖLÜM '+String(e.episode_number).padStart(2,'0')+'</b><small>'+escapeHtml(e.title||'')+'</small></span><span>›</span></button>').join('');
 $('episodeList').querySelectorAll('[data-episode]').forEach(b=>b.addEventListener('click',async()=>{closeDrawers();await loadEpisode(b.dataset.episode,true);}));
}
function renderSpeeds(){
 $('speedOptions').innerHTML=[0.75,1,1.25,1.5,2].map(v=>'<button type="button" data-speed="'+v+'" class="'+(speed===v?'active':'')+'">'+v+'×</button>').join('');
 $('speedOptions').querySelectorAll('[data-speed]').forEach(b=>b.addEventListener('click',()=>{speed=Number(b.dataset.speed);$('video').playbackRate=speed;$('speed').firstChild.textContent=speed+'×';renderSpeeds();closeDrawers();}));
}
$('back').addEventListener('click',()=>{if(history.length>1)history.back();else location.href='./catalog.html';});
$('episodesButton').addEventListener('click',()=>{$('speedDrawer').classList.remove('open');$('episodeDrawer').classList.toggle('open');});
$('closeEpisodes').addEventListener('click',()=>$('episodeDrawer').classList.remove('open'));
$('speed').addEventListener('click',()=>{$('episodeDrawer').classList.remove('open');$('speedDrawer').classList.toggle('open');});
$('closeSpeed').addEventListener('click',()=>$('speedDrawer').classList.remove('open'));
$('subtitles').addEventListener('click',()=>{showState('Altyazı henüz eklenmedi','Bu bölüm için yayınlanmış altyazı dosyası bulunmuyor.');setTimeout(()=>{if(!$('episodeDrawer').classList.contains('open')&&!$('speedDrawer').classList.contains('open'))hideState();},2600);});
$('share').addEventListener('click',async()=>{const d={title:$('seriesTitle').textContent,text:$('episodeTitle').textContent,url:location.href};try{if(navigator.share)await navigator.share(d);else if(navigator.clipboard?.writeText){await navigator.clipboard.writeText(location.href);showState('Bağlantı kopyalandı','Bölüm bağlantısı panoya kopyalandı.');setTimeout(hideState,1800);}else showState('Paylaşım desteklenmiyor','Bu tarayıcı bağlantı paylaşımını desteklemiyor.');}catch(_){/* User dismissed share sheet. */}});
$('video').addEventListener('error',()=>showState('Video açılamadı','Video dosyası desteklenmiyor veya oynatma bağlantısının süresi dolmuş olabilir. Kataloğa dönüp tekrar deneyebilirsin.','<a class="primary" href="./catalog.html">Kataloğa dön</a>'));
renderSpeeds();if(!episodeId)showState('Bölüm seçilmedi','Oynatmak için katalogdan bir bölüm seç.','<a class="primary" href="./catalog.html">Kataloğa git</a>');else await loadEpisode(episodeId);

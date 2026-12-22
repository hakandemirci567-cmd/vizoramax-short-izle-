import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/+esm';

const SUPABASE_URL = 'https://yqctoazgjnlrnhlukfmj.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_38rlD_t6VQtDDNJsHVH7DA_I42_gyOF';
const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: { autoRefreshToken: true, persistSession: true, detectSessionInUrl: true }
});
const $ = (id) => document.getElementById(id);
const state = { user: null, producer: null, series: [], episodes: [], busy: false };

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[c]);
}
function showMessage(message, kind = 'info') {
  $('message').className = 'message ' + kind;
  $('message').textContent = message;
  $('message').hidden = false;
}
function clearMessage() { $('message').hidden = true; $('message').textContent = ''; }
function setBusy(value) {
  state.busy = value;
  document.querySelectorAll('[data-action], form button').forEach((el) => {
    el.disabled = value;
  });
}
function slugify(value) {
  return value.toLocaleLowerCase('tr-TR')
    .replaceAll('ı', 'i').replaceAll('ğ', 'g').replaceAll('ü', 'u')
    .replaceAll('ş', 's').replaceAll('ö', 'o').replaceAll('ç', 'c')
    .normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 150);
}
function formatBytes(bytes) {
  if (bytes < 1024 * 1024) return Math.round(bytes / 1024) + ' KB';
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
}
function extensionOf(name) { return String(name).split('.').pop().toLowerCase(); }
function setProgress(label, percent) {
  $('progressWrap').hidden = false;
  $('progressLabel').textContent = label;
  $('progressBar').style.width = Math.max(0, Math.min(100, percent)) + '%';
  $('progressPercent').textContent = Math.round(percent) + '%';
}
function hideProgress() { $('progressWrap').hidden = true; $('progressBar').style.width = '0%'; }

async function requireActiveProducer() {
  const { data: { user }, error: userError } = await supabase.auth.getUser();
  if (userError || !user) throw new Error('Önce ortak hesabınızla giriş yapın.');
  if (!user.email_confirmed_at) throw new Error('İçerik Stüdyosu için e-posta doğrulaması gerekli.');
  state.user = user;
  const { data: profile, error } = await supabase.from('producer_profiles')
    .select('id,studio_name,account_status')
    .eq('user_id', user.id).maybeSingle();
  if (error) throw error;
  if (!profile || profile.account_status !== 'active') {
    throw new Error('İçerik Stüdyosu yalnızca yönetici tarafından etkinleştirilmiş içerik üreticisi hesaplarına açıktır.');
  }
  state.producer = profile;
  $('studioName').textContent = profile.studio_name;
  $('identity').textContent = user.email || '';
  $('app').hidden = false;
}

async function loadData() {
  const [seriesResult, episodeResult] = await Promise.all([
    supabase.from('series')
      .select('id,title,slug,synopsis,category,original_language,status,poster_path,created_at')
      .eq('producer_id', state.producer.id)
      .order('created_at', { ascending: false }),
    supabase.from('episodes')
      .select('id,series_id,episode_number,title,synopsis,duration_seconds,status,video_object_path,created_at')
      .order('episode_number', { ascending: true })
  ]);
  if (seriesResult.error) throw seriesResult.error;
  if (episodeResult.error) throw episodeResult.error;
  const ownedIds = new Set((seriesResult.data || []).map((s) => s.id));
  state.series = seriesResult.data || [];
  state.episodes = (episodeResult.data || []).filter((e) => ownedIds.has(e.series_id));
  render();
}
function render() {
  const selectable = state.series.filter((s) => s.status === 'draft');
  $('episodeSeries').innerHTML = selectable.length
    ? selectable.map((s) => '<option value="' + escapeHtml(s.id) + '">' + escapeHtml(s.title) + ' · ' + escapeHtml(s.status) + '</option>').join('')
    : '<option value="">Bölüm eklemek için taslak dizi oluşturun</option>';
  $('episodeSeries').disabled = selectable.length === 0;
  $('seriesList').innerHTML = state.series.length ? state.series.map((series) => {
    const episodes = state.episodes.filter((e) => e.series_id === series.id);
    const canSubmit = series.status === 'draft' && episodes.some((e) => e.status === 'draft' && e.video_object_path);
    return '<article class="series-card"><div class="series-head"><div><h3>' + escapeHtml(series.title) +
      '</h3><p class="muted">' + escapeHtml(series.category || 'Kategori yok') + ' · ' +
      escapeHtml(series.original_language || 'tr') + ' · <b>' + escapeHtml(series.status) +
      '</b></p><p class="muted">' + escapeHtml(series.synopsis || 'Açıklama eklenmemiş') +
      '</p></div><span class="pill">' + episodes.length + ' bölüm</span></div>' +
      (series.status === 'draft' ? '<div class="actions"><label class="file-btn">Afiş yükle<input type="file" accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp" data-cover-series="' + escapeHtml(series.id) + '"></label>' +
      (canSubmit ? '<button class="btn" data-action="submit-series" data-id="' + escapeHtml(series.id) + '">Diziyi incelemeye gönder</button>' : '<span class="muted">İnceleme için en az bir doğrulanmış bölüm videosu gerekli.</span>') + '</div>' : '') +
      '<div class="episode-list">' + (episodes.length ? episodes.map((episode) => {
        const hasVideo = Boolean(episode.video_object_path);
        const canEpisodeSubmit = hasVideo && episode.status === 'draft' && ['review','published'].includes(series.status);
        return '<div class="episode-row"><div><b>BÖLÜM ' + String(episode.episode_number).padStart(2, '0') +
          ' · ' + escapeHtml(episode.title) + '</b><small>' + escapeHtml(episode.status) + ' · ' +
          (hasVideo ? 'Video doğrulandı' : 'Video yüklenmedi') + '</small></div><div class="episode-actions">' +
          (episode.status === 'draft' ? '<label class="file-btn small">Video yükle<input type="file" accept=".mp4,.mov,.webm,video/mp4,video/quicktime,video/webm" data-video-episode="' + escapeHtml(episode.id) + '" data-series="' + escapeHtml(series.id) + '"></label>' : '') +
          (canEpisodeSubmit ? '<button class="btn small" data-action="submit-episode" data-id="' + escapeHtml(episode.id) + '">İncelemeye gönder</button>' : '') +
          '</div></div>';
      }).join('') : '<p class="empty">Henüz bölüm eklenmemiş.</p>') + '</div></article>';
  }).join('') : '<div class="empty">Henüz diziniz yok. İlk dizi taslağınızı aşağıdaki formdan oluşturabilirsiniz.</div>';
}
async function createSeries(event) {
  event.preventDefault(); clearMessage();
  const title = $('seriesTitle').value.trim();
  const slug = slugify($('seriesSlug').value.trim() || title);
  if (!slug) throw new Error('Dizi bağlantı adı oluşturulamadı.');
  const { data, error } = await supabase.rpc('producer_create_series', {
    p_title: title, p_slug: slug, p_synopsis: $('seriesSynopsis').value.trim() || null,
    p_category: $('seriesCategory').value.trim() || null,
    p_original_language: $('seriesLanguage').value.trim() || 'tr'
  });
  if (error) throw error;
  $('createSeriesForm').reset();
  $('seriesSlug').dataset.edited = '';
  showMessage('Dizi taslağı oluşturuldu. Şimdi bölüm ekleyebilirsiniz.', 'success');
  await loadData();
  $('episodeSeries').value = data;
}
async function createEpisode(event) {
  event.preventDefault(); clearMessage();
  const seriesId = $('episodeSeries').value;
  if (!seriesId) throw new Error('Önce bir dizi seçin.');
  const duration = $('episodeDuration').value.trim();
  const { error } = await supabase.rpc('producer_create_episode', {
    p_series_id: seriesId,
    p_episode_number: Number($('episodeNumber').value),
    p_title: $('episodeTitle').value.trim(),
    p_synopsis: $('episodeSynopsis').value.trim() || null,
    p_duration_seconds: duration ? Number(duration) : null
  });
  if (error) throw error;
  $('createEpisodeForm').reset();
  showMessage('Bölüm taslağı oluşturuldu. İncelemeye göndermeden önce videosunu yükleyin.', 'success');
  await loadData();
}
async function createUploadTicket({ mediaKind, seriesId, episodeId, file }) {
  const { data, error } = await supabase.functions.invoke('create-media-upload', {
    body: {
      media_kind: mediaKind, series_id: seriesId, episode_id: episodeId || null,
      file_name: file.name, content_type: file.type.toLowerCase(), file_size_bytes: file.size
    }
  });
  if (error) throw new Error('Güvenli yükleme bileti alınamadı: ' + error.message);
  if (!data?.upload_id || !data?.path || !data?.token || !data?.bucket) {
    throw new Error('Yükleme servisi beklenen güvenli bileti döndürmedi.');
  }
  return data;
}
async function uploadCover(seriesId, file) {
  const ext = extensionOf(file.name);
  const allowed = { jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp' };
  if (allowed[ext] !== file.type.toLowerCase() || file.size > 10 * 1024 * 1024) {
    throw new Error('Afiş JPG, PNG veya WebP olmalı ve 10 MB sınırını aşmamalı.');
  }
  const ticket = await createUploadTicket({ mediaKind: 'cover', seriesId, file });
  setProgress('Afiş yükleniyor', 10);
  const { error: uploadError } = await supabase.storage.from(ticket.bucket)
    .uploadToSignedUrl(ticket.path, ticket.token, file, { contentType: file.type, upsert: false });
  if (uploadError) throw uploadError;
  setProgress('Afiş doğrulanıyor', 85);
  const { data, error } = await supabase.functions.invoke('complete-media-upload', {
    body: { upload_id: ticket.upload_id }
  });
  if (error || !data?.success) throw new Error('Afiş doğrulaması tamamlanamadı: ' + (error?.message || data?.error || 'Bilinmeyen hata'));
  setProgress('Afiş hazır', 100);
  await loadData();
}
async function uploadVideo(seriesId, episodeId, file) {
  const ext = extensionOf(file.name);
  const allowed = { mp4: 'video/mp4', mov: 'video/quicktime', webm: 'video/webm' };
  if (allowed[ext] !== file.type.toLowerCase() || file.size <= 0 || file.size > 512 * 1024 * 1024) {
    throw new Error('Video MP4, MOV veya WebM olmalı ve 512 MB sınırını aşmamalı.');
  }
  const { data: { session }, error: sessionError } = await supabase.auth.getSession();
  if (sessionError || !session?.access_token) throw new Error('Güvenli yükleme için oturum yenilenemedi.');
  const ticket = await createUploadTicket({ mediaKind: 'video', seriesId, episodeId, file });
  if (!ticket.upload_endpoint) throw new Error('Yeniden başlatılabilir video yükleme adresi eksik.');
  const { Upload } = await import('https://cdn.jsdelivr.net/npm/tus-js-client@4.3.1/+esm');
  setProgress('Video yükleniyor', 0);
  await new Promise((resolve, reject) => {
    const upload = new Upload(file, {
      endpoint: ticket.upload_endpoint,
      retryDelays: [0, 3000, 5000, 10000, 20000],
      headers: {
        authorization: 'Bearer ' + session.access_token,
        apikey: SUPABASE_PUBLISHABLE_KEY,
        'x-signature': ticket.token
      },
      metadata: {
        bucketName: ticket.bucket,
        objectName: ticket.path,
        contentType: file.type,
        cacheControl: '3600'
      },
      uploadDataDuringCreation: true,
      removeFingerprintOnSuccess: true,
      chunkSize: 6 * 1024 * 1024,
      onError: reject,
      onProgress: (uploaded, total) => setProgress('Video yükleniyor · ' + formatBytes(uploaded) + ' / ' + formatBytes(total), total ? uploaded / total * 90 : 0),
      onSuccess: resolve
    });
    upload.start();
  });
  setProgress('Video dosyası doğrulanıyor', 92);
  const { data, error } = await supabase.functions.invoke('complete-media-upload', {
    body: { upload_id: ticket.upload_id }
  });
  if (error || !data?.success) throw new Error('Video yüklemesi tamamlandı ancak doğrulama başarısız: ' + (error?.message || data?.error || 'Bilinmeyen hata'));
  setProgress('Video yüklendi ve dosya imzası doğrulandı', 100);
  await loadData();
}
async function submitSeries(id) {
  if (!confirm('Diziyi ve taslak bölümlerini yönetici incelemesine göndermek istiyor musunuz?')) return;
  const { error } = await supabase.rpc('producer_submit_series_for_review', { p_series_id: id });
  if (error) throw error;
  showMessage('Dizi incelemeye gönderildi. Yayın kararı yönetici tarafından verilecektir.', 'success');
  await loadData();
}
async function submitEpisode(id) {
  if (!confirm('Bu bölümü yönetici incelemesine göndermek istiyor musunuz?')) return;
  const { error } = await supabase.rpc('producer_submit_episode_for_review', { p_episode_id: id });
  if (error) throw error;
  showMessage('Bölüm incelemeye gönderildi. Yayın kararı yönetici tarafından verilecektir.', 'success');
  await loadData();
}
async function run(task) {
  if (state.busy) return;
  setBusy(true); clearMessage();
  try { await task(); }
  catch (error) { showMessage(error?.message || 'İşlem tamamlanamadı.', 'error'); }
  finally { setBusy(false); }
}
$('createSeriesForm').addEventListener('submit', (e) => run(() => createSeries(e)));
$('createEpisodeForm').addEventListener('submit', (e) => run(() => createEpisode(e)));
$('seriesTitle').addEventListener('input', () => {
  if (!$('seriesSlug').dataset.edited) $('seriesSlug').value = slugify($('seriesTitle').value);
});
$('seriesSlug').addEventListener('input', () => { $('seriesSlug').dataset.edited = '1'; });
$('seriesList').addEventListener('click', (event) => {
  const button = event.target.closest('[data-action]');
  if (!button) return;
  run(() => button.dataset.action === 'submit-series'
    ? submitSeries(button.dataset.id) : submitEpisode(button.dataset.id));
});
$('seriesList').addEventListener('change', (event) => {
  const input = event.target;
  if (input.matches('[data-video-episode]')) {
    const file = input.files?.[0]; if (!file) return;
    run(async () => {
      try { await uploadVideo(input.dataset.series, input.dataset.videoEpisode, file); }
      finally { input.value = ''; setTimeout(hideProgress, 1800); }
    });
  }
  if (input.matches('[data-cover-series]')) {
    const file = input.files?.[0]; if (!file) return;
    run(async () => {
      try { await uploadCover(input.dataset.coverSeries, file); }
      finally { input.value = ''; setTimeout(hideProgress, 1800); }
    });
  }
});
$('logout').addEventListener('click', async () => {
  await supabase.auth.signOut();
  location.href = './partner-portal.html';
});
$('refresh').addEventListener('click', () => run(loadData));
try {
  await requireActiveProducer();
  await loadData();
} catch (error) {
  $('fatal').hidden = false;
  $('fatal').textContent = error?.message || 'İçerik Stüdyosu yüklenemedi.';
  $('app').hidden = true;
}

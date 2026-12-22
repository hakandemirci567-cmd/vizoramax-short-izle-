import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/+esm';

const SUPABASE_URL = 'https://yqctoazgjnlrnhlukfmj.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_38rlD_t6VQtDDNJsHVH7DA_I42_gyOF';
const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
});

const $ = (id) => document.getElementById(id);
const categoryNames = {
  romance: 'Romantik', romantik: 'Romantik', romance_drama: 'Romantik',
  action: 'Aksiyon', aksiyon: 'Aksiyon',
  fantasy: 'Fantastik', fantastik: 'Fantastik',
  drama: 'Dram', dram: 'Dram',
  thriller: 'Gerilim', gerilim: 'Gerilim',
  comedy: 'Komedi', komedi: 'Komedi',
  history: 'Tarih', tarih: 'Tarih',
  horror: 'Korku', korku: 'Korku'
};
const categoryKeys = {
  romance: 'romance', romantik: 'romance', romance_drama: 'romance',
  action: 'action', aksiyon: 'action',
  fantasy: 'fantasy', fantastik: 'fantasy',
  drama: 'drama', dram: 'drama',
  thriller: 'thriller', gerilim: 'thriller',
  comedy: 'comedy', komedi: 'comedy',
  history: 'history', tarih: 'history',
  horror: 'horror', korku: 'horror'
};
let series = [];
let episodesBySeries = {};
let activeCategory = 'all';

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (char) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[char]);
}
function categoryLabel(value) {
  const key = String(value || '').toLowerCase().trim();
  return categoryNames[key] || (value ? String(value) : 'Dizi');
}
function showError(message) {
  $('status').textContent = 'Katalog yüklenemedi.';
  $('catalog').innerHTML = '<div class="error">' + escapeHtml(message) +
    '<br><button class="retry" id="retryButton">Yeniden dene</button></div>';
  $('retryButton')?.addEventListener('click', loadCatalog);
}
function renderFilters() {
  const values = [...new Set(series.map((item) => item.categoryKey).filter(Boolean))];
  const all = [{ key: 'all', label: 'Tümü' }, ...values.map((key) => ({
    key, label: categoryLabel(series.find((item) => item.categoryKey === key)?.category)
  }))];
  $('filters').innerHTML = all.map((item) =>
    '<button class="filter ' + (activeCategory === item.key ? 'active' : '') +
    '" data-category="' + escapeHtml(item.key) + '">' + escapeHtml(item.label) + '</button>'
  ).join('');
  $('filters').querySelectorAll('[data-category]').forEach((button) => {
    button.addEventListener('click', () => {
      activeCategory = button.dataset.category;
      renderFilters();
      renderCatalog();
    });
  });
}
function renderCatalog() {
  const visible = activeCategory === 'all'
    ? series
    : series.filter((item) => item.categoryKey === activeCategory);
  if (!visible.length) {
    $('catalog').innerHTML = '<div class="empty"><strong>Henüz yayınlanmış dizi yok</strong>İçerik üreticilerinin dizileri yayınlandığında burada görünecek. Şu anda veritabanında yayınlanmış içerik bulunmuyor.</div>';
    return;
  }
  $('catalog').innerHTML = visible.map((item) => {
    const count = (episodesBySeries[item.id] || []).length;
    const initial = escapeHtml(item.title.trim().slice(0, 1).toLocaleUpperCase('tr-TR'));
    return '<button class="series" data-series="' + escapeHtml(item.id) + '">' +
      '<div class="poster" aria-hidden="true">' +
      (item.posterUrl
        ? '<img src="' + escapeHtml(item.posterUrl) + '" alt="" loading="lazy" decoding="async">'
        : initial) + '</div>' +
      '<div class="series-info"><div class="series-title">' + escapeHtml(item.title) +
      '</div><div class="meta">' + escapeHtml(categoryLabel(item.category)) +
      ' · ' + count + ' bölüm</div></div></button>';
  }).join('');
  $('catalog').querySelectorAll('[data-series]').forEach((button) => {
    button.addEventListener('click', () => openSeries(button.dataset.series));
  });
}
async function loadArtworkUrls() {
  const ids = series.map((item) => item.id);
  const urlsBySeries = new Map();
  for (let offset = 0; offset < ids.length; offset += 20) {
    const batch = ids.slice(offset, offset + 20);
    try {
      const { data, error } = await supabase.functions.invoke(
        'get-public-series-artwork-urls',
        { body: { series_ids: batch } }
      );
      if (error) {
        console.info('Published artwork endpoint is not available yet.');
        return;
      }
      for (const poster of (data?.posters || [])) {
        if (poster?.series_id && poster?.poster_url) {
          urlsBySeries.set(poster.series_id, poster.poster_url);
        }
      }
    } catch (_) {
      // Keep the catalogue usable with its designed initials if artwork is unavailable.
      return;
    }
  }
  series = series.map((item) => ({
    ...item,
    posterUrl: urlsBySeries.get(item.id) || null
  }));
}

function openSeries(id) {
  const item = series.find((entry) => entry.id === id);
  if (!item) return;
  const episodes = episodesBySeries[id] || [];
  $('dialogTitle').textContent = item.title;
  $('dialogMeta').textContent = categoryLabel(item.category) + ' · ' + episodes.length + ' bölüm';
  $('dialogSynopsis').textContent = item.synopsis || 'Bu dizi için henüz tanıtım metni eklenmemiş.';
  $('episodes').innerHTML = episodes.length ? episodes.map((episode) =>
    '<button type="button" class="episode" data-episode="' + escapeHtml(episode.id) + '"><span><strong>BÖLÜM ' +
    String(episode.episode_number).padStart(2, '0') + '</strong><small>' +
    escapeHtml(episode.title) + (episode.duration_seconds ? ' · ' +
    Math.floor(episode.duration_seconds / 60) + ' dk' : '') +
    '</small></span><span class="watch-label">İZLE ›</span></button>'
  ).join('') : '<p class="meta">Bu dizi için henüz yayınlanmış bölüm yok.</p>';
  $('episodes').querySelectorAll('[data-episode]').forEach((button) => {
    button.addEventListener('click', () => {
      location.href = './player.html?episode=' + encodeURIComponent(button.dataset.episode);
    });
  });
  $('modal').classList.add('open');
}
$('closeDialog').addEventListener('click', () => $('modal').classList.remove('open'));
$('modal').addEventListener('click', (event) => {
  if (event.target === $('modal')) $('modal').classList.remove('open');
});
document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') $('modal').classList.remove('open');
});

async function loadCatalog() {
  $('status').textContent = 'Yayınlanmış diziler Supabase üzerinden alınıyor…';
  $('catalog').innerHTML = '';
  try {
    const { data: rows, error } = await supabase
      .from('series')
      .select('id,slug,title,synopsis,poster_path,category,status,sort_order,content_type,original_language,created_at')
      .eq('status', 'published')
      .order('sort_order', { ascending: true })
      .order('created_at', { ascending: false })
      .limit(100);
    if (error) throw error;
    series = (rows || []).map((row) => {
      const rawCategory = String(row.category || '').toLowerCase().trim();
      return { ...row, categoryKey: categoryKeys[rawCategory] || rawCategory || 'drama' };
    });
    episodesBySeries = {};
    if (series.length) {
      const { data: episodeRows, error: episodeError } = await supabase
        .from('episodes')
        .select('id,series_id,episode_number,title,synopsis,duration_seconds,published_at')
        .eq('status', 'published')
        .in('series_id', series.map((item) => item.id))
        .order('episode_number', { ascending: true });
      if (episodeError) throw episodeError;
      for (const episode of (episodeRows || [])) {
        (episodesBySeries[episode.series_id] ||= []).push(episode);
      }
    }
    await loadArtworkUrls();
    renderFilters();
    renderCatalog();
    $('status').textContent = series.length
      ? series.length + ' yayınlanmış dizi listelendi.'
      : 'Bağlantı başarılı · Yayınlanmış dizi sayısı: 0';
    try {
      const { data: partners, error: partnerError } = await supabase
        .from('brand_partners')
        .select('id,display_name,website_url,display_order')
        .eq('is_active', true)
        .eq('permission_confirmed', true)
        .order('display_order', { ascending: true });
      if (!partnerError && partners?.length) {
        $('partners').hidden = false;
        $('partners').innerHTML = partners.map((partner) =>
          '<span class="partner">' + escapeHtml(partner.display_name) + '</span>'
        ).join('');
      } else {
        $('partners').hidden = true;
      }
    } catch (_) {
      $('partners').hidden = true;
    }
  } catch (error) {
    showError(error?.message || 'Veritabanına bağlanırken beklenmeyen bir hata oluştu.');
  }
}

await loadCatalog();

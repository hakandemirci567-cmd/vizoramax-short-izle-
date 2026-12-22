(() => {
  const addPartnerEntry = () => {
    if (!document.getElementById('vz-live-catalog-entry')) {
      const catalog = document.createElement('a');
      catalog.id = 'vz-live-catalog-entry';
      catalog.href = './catalog.html';
      catalog.textContent = 'Gerçek Katalog';
      catalog.setAttribute('aria-label', 'Supabase üzerinden yayınlanmış dizileri görüntüle');
      catalog.style.cssText = [
        'position:fixed','right:14px','bottom:184px','z-index:9999',
        'display:inline-flex','align-items:center','justify-content:center',
        'min-height:42px','padding:0 16px','border:1px solid #b28a42',
        'border-radius:999px','background:linear-gradient(120deg,#3a2350,#21142e)',
        'color:#fff','font:800 13px system-ui,sans-serif',
        'text-decoration:none','box-shadow:0 8px 24px #0008'
      ].join(';');
      document.body.appendChild(catalog);
    }
    if (!document.getElementById('vz-account-entry')) {
      const account = document.createElement('a');
      account.id = 'vz-account-entry';
      account.href = './auth.html';
      account.textContent = 'Üye Girişi';
      account.setAttribute('aria-label', 'Gerçek hesap girişi ve kayıt');
      account.style.cssText = [
        'position:fixed','right:14px','bottom:132px','z-index:9999',
        'display:inline-flex','align-items:center','justify-content:center',
        'min-height:42px','padding:0 16px','border:1px solid #9a65d5',
        'border-radius:999px','background:linear-gradient(120deg,#3a2350,#21142e)',
        'color:#fff','font:800 13px system-ui,sans-serif',
        'letter-spacing:.01em','text-decoration:none',
        'box-shadow:0 8px 24px #0008'
      ].join(';');
      document.body.appendChild(account);
    }
    if (document.getElementById('vz-partner-entry')) return;
    const link = document.createElement('a');
    link.id = 'vz-partner-entry';
    link.href = './partner-portal.html';
    link.textContent = 'Ortak Paneli';
    link.setAttribute('aria-label', 'İçerik üreticisi ve ortak firma giriş paneli');
    link.style.cssText = [
      'position:fixed','right:14px','bottom:82px','z-index:9999',
      'display:inline-flex','align-items:center','justify-content:center',
      'min-height:42px','padding:0 16px','border:1px solid #f5bd48',
      'border-radius:999px','background:linear-gradient(120deg,#ffe18c,#d99a27)',
      'color:#1b1203','font:800 13px system-ui,sans-serif',
      'letter-spacing:.01em','text-decoration:none',
      'box-shadow:0 8px 24px #0008'
    ].join(';');
    document.body.appendChild(link);
  };
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', addPartnerEntry, { once: true });
  } else addPartnerEntry();
})();

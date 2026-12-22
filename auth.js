import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/+esm';

const SUPABASE_URL = 'https://yqctoazgjnlrnhlukfmj.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_38rlD_t6VQtDDNJsHVH7DA_I42_gyOF';
const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    autoRefreshToken: true,
    persistSession: true,
    detectSessionInUrl: true,
    flowType: 'implicit'
  }
});

const $ = (id) => document.getElementById(id);
const forms = ['loginForm', 'signupForm', 'forgotForm', 'resetForm'];
let recoveryMode = new URLSearchParams(location.search).get('mode') === 'recovery';

function showForm(name) {
  for (const id of forms) $(id).classList.toggle('hidden', id !== name);
  const signup = name === 'signupForm';
  $('loginTab').setAttribute('aria-selected', String(!signup));
  $('signupTab').setAttribute('aria-selected', String(signup));
  $('loginTab').classList.toggle('hidden', name === 'forgotForm' || name === 'resetForm');
  $('signupTab').classList.toggle('hidden', name === 'forgotForm' || name === 'resetForm');
  $('forgotButton').classList.toggle('hidden', name !== 'loginForm');
  clearMessages();
}
function clearMessages() {
  $('notice').classList.add('hidden'); $('notice').textContent = '';
  $('error').classList.add('hidden'); $('error').textContent = '';
}
function notice(message, kind = 'success') {
  $('notice').textContent = message;
  $('notice').className = 'message ' + kind;
  $('notice').classList.remove('hidden');
}
function fail(error) {
  $('error').textContent = error?.message || 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';
  $('error').classList.remove('hidden');
}
function busy(button, state, label) {
  const el = $(button);
  if (state) { el.dataset.original = el.textContent; el.disabled = true; el.textContent = label || 'Lütfen bekleyin…'; }
  else { el.disabled = false; el.textContent = el.dataset.original || el.textContent; }
}
function showSignedIn(user) {
  $('authForms').classList.add('hidden');
  $('signedIn').classList.remove('hidden');
  $('userEmail').textContent = user?.email || 'Hesabınız';
}
function showSignedOut() {
  $('authForms').classList.remove('hidden');
  $('signedIn').classList.add('hidden');
}
function emailRedirect() {
  return location.origin + location.pathname;
}

$('loginTab').addEventListener('click', () => showForm('loginForm'));
$('signupTab').addEventListener('click', () => showForm('signupForm'));
$('forgotButton').addEventListener('click', () => { $('forgotEmail').value = $('loginEmail').value; showForm('forgotForm'); });
$('backLoginButton').addEventListener('click', () => showForm('loginForm'));

$('loginForm').addEventListener('submit', async (event) => {
  event.preventDefault(); clearMessages(); busy('loginButton', true);
  try {
    const { data, error } = await supabase.auth.signInWithPassword({
      email: $('loginEmail').value.trim(),
      password: $('loginPassword').value
    });
    if (error) throw error;
    if (!data.session) throw new Error('Oturum açılamadı. E-posta doğrulamasını tamamladığınızdan emin olun.');
    showSignedIn(data.user);
  } catch (error) { fail(error); }
  finally { busy('loginButton', false); }
});

$('signupForm').addEventListener('submit', async (event) => {
  event.preventDefault(); clearMessages();
  const password = $('signupPassword').value;
  if (password !== $('signupPasswordAgain').value) { fail(new Error('Şifreler eşleşmiyor.')); return; }
  if (password.length < 8) { fail(new Error('Şifre en az 8 karakter olmalıdır.')); return; }
  busy('signupButton', true);
  try {
    const { data, error } = await supabase.auth.signUp({
      email: $('signupEmail').value.trim(),
      password,
      options: { emailRedirectTo: emailRedirect() }
    });
    if (error) throw error;
    if (data.session) showSignedIn(data.user);
    else notice('Kayıt isteğin alındı. E-posta adresine gönderilen doğrulama bağlantısına tıklayarak hesabını etkinleştir. E-posta gelmezse gereksiz/spam klasörünü de kontrol et.');
  } catch (error) { fail(error); }
  finally { busy('signupButton', false); }
});

$('forgotForm').addEventListener('submit', async (event) => {
  event.preventDefault(); clearMessages(); busy('sendResetButton', true);
  try {
    const { error } = await supabase.auth.resetPasswordForEmail($('forgotEmail').value.trim(), {
      redirectTo: emailRedirect() + '?mode=recovery'
    });
    if (error) throw error;
    notice('Şifre sıfırlama isteği işlendi. Bu e-posta adresi için hesap varsa sıfırlama bağlantısı gönderilir. Gelen bağlantıyı açarak yeni şifreni belirleyebilirsin.');
  } catch (error) { fail(error); }
  finally { busy('sendResetButton', false); }
});

$('resetForm').addEventListener('submit', async (event) => {
  event.preventDefault(); clearMessages();
  const password = $('newPassword').value;
  if (password !== $('newPasswordAgain').value) { fail(new Error('Yeni şifreler eşleşmiyor.')); return; }
  if (password.length < 8) { fail(new Error('Şifre en az 8 karakter olmalıdır.')); return; }
  busy('savePasswordButton', true);
  try {
    const { data, error } = await supabase.auth.updateUser({ password });
    if (error) throw error;
    recoveryMode = false;
    history.replaceState({}, document.title, location.pathname);
    notice('Şifren başarıyla güncellendi. Hesabınla devam edebilirsin.');
    if (data.user) showSignedIn(data.user);
  } catch (error) { fail(error); }
  finally { busy('savePasswordButton', false); }
});

$('logoutButton').addEventListener('click', async () => {
  clearMessages(); busy('logoutButton', true);
  try {
    const { error } = await supabase.auth.signOut();
    if (error) throw error;
    showSignedOut(); showForm('loginForm'); notice('Güvenli çıkış yapıldı.');
  } catch (error) { fail(error); }
  finally { busy('logoutButton', false); }
});

supabase.auth.onAuthStateChange((event, session) => {
  if (event === 'PASSWORD_RECOVERY') {
    recoveryMode = true; showSignedOut(); showForm('resetForm');
    notice('Yeni şifreni belirle.');
    return;
  }
  if (session?.user && !recoveryMode) showSignedIn(session.user);
  else if (!session && !recoveryMode) showSignedOut();
});

const { data: { session }, error: sessionError } = await supabase.auth.getSession();
if (sessionError) fail(sessionError);
if (recoveryMode) {
  showSignedOut(); showForm('resetForm');
  notice('Yeni şifreni belirle.');
} else if (session?.user) showSignedIn(session.user);
else { showSignedOut(); showForm('loginForm'); }

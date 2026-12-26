// ===== Fonctions communes à toutes les pages web =====

// Les dossiers web/ et api/ sont frères : on remonte d'un niveau.
// Si votre API est ailleurs, changez simplement cette ligne.
const API_BASE = '../api';

const STATUT_LABEL = { ouvert: 'Ouvert', en_cours: 'En cours', resolu: 'Résolu', ferme: 'Fermé' };
const PRIORITE_LABEL = { basse: 'Basse', normale: 'Normale', haute: 'Haute' };
const ROLE_LABEL = { employe: 'Employé', technicien: 'Technicien', admin: 'Administrateur' };
const ACTION_LABEL = { creation: 'Création', statut: 'Statut', assignation: 'Assignation', modification: 'Modification', photo: 'Photo' };

const $ = id => document.getElementById(id);

// --- Session (jeton stocké dans le navigateur) ---
function getUser() {
  try { return JSON.parse(localStorage.getItem('user')); } catch { return null; }
}
function saveSession(token, user) {
  localStorage.setItem('token', token);
  localStorage.setItem('user', JSON.stringify(user));
}
function clearSession() {
  localStorage.removeItem('token');
  localStorage.removeItem('user');
}
// Vraie déconnexion : on invalide d'abord le jeton CÔTÉ SERVEUR, puis on nettoie le navigateur.
async function logout() {
  try { await api('/auth/logout.php', { method: 'POST', body: {}, noRedirect: true }); } catch (e) { /* hors ligne : on déconnecte quand même */ }
  clearSession();
  location.href = 'index.html';
}
// À appeler en haut des pages protégées : technicien ou admin (+ rôle admin exigé si $adminOnly).
function requireStaff(adminOnly = false) {
  const u = getUser();
  const okRole = u && (adminOnly ? u.role === 'admin' : (u.role === 'technicien' || u.role === 'admin'));
  if (!u || !localStorage.getItem('token') || !okRole) {
    clearSession();
    location.href = 'index.html';
    throw new Error('redirect');
  }
  return u;
}

// --- Appel de l'API : ajoute le jeton, décode le JSON, lève une erreur lisible ---
// Option meta:true -> retourne { data, meta } (pour les listes paginées).
async function api(path, { method = 'GET', body = null, meta = false, noRedirect = false } = {}) {
  const headers = {};
  const token = localStorage.getItem('token');
  if (token) headers['Authorization'] = 'Bearer ' + token;
  if (body && !(body instanceof FormData)) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(body);
  }
  let res;
  try {
    res = await fetch(API_BASE + path, { method, headers, body });
  } catch (e) {
    throw new Error("Impossible de joindre l'API (Apache est-il démarré ?)");
  }
  const json = await res.json().catch(() => ({}));
  if (res.status === 401 && token && !noRedirect) { clearSession(); location.href = 'index.html'; }
  if (!res.ok || json.success === false) {
    const err = new Error(json.message || 'Erreur ' + res.status);
    err.errors = json.errors || {};
    err.status = res.status;
    throw err;
  }
  return meta ? { data: json.data, meta: json.meta } : json.data;
}

// Message d'erreur + détail par champ (ex. « titre : Entre 3 et 150 caractères »)
function errText(err) {
  const d = err.errors && Object.entries(err.errors).map(([k, v]) => `${k} : ${Array.isArray(v) ? v.join(', ') : v}`).join(' · ');
  return d ? `${err.message} — ${d}` : err.message;
}
function showMsg(id, text, type = 'error') {
  $(id).innerHTML = text ? `<div class="alert ${type}">${escapeHtml(text)}</div>` : '';
}

// --- Utilitaires d'affichage ---
// escapeHtml : indispensable pour empêcher l'injection de code (faille XSS)
// quand on affiche du texte saisi par les utilisateurs.
function escapeHtml(s) {
  return String(s ?? '').replace(/[&<>"']/g, c => (
    { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}
function fmtDate(s) {
  if (!s) return '';
  return new Date(s.replace(' ', 'T')).toLocaleString('fr-FR', { dateStyle: 'short', timeStyle: 'short' });
}
function fmtDay(s) {
  if (!s) return '—';
  const [y, m, d] = s.split('-');
  return `${d}/${m}/${y}`;
}
function badgeStatut(s) { return `<span class="badge s-${s}">${STATUT_LABEL[s] || s}</span>`; }
function badgePriorite(p) { return `<span class="badge p-${p}">${PRIORITE_LABEL[p] || p}</span>`; }
function badgeEcheance(t) {
  if (!t.date_limite) return '<span class="meta">—</span>';
  return `<span class="due ${t.en_retard ? 'late' : ''}">${t.en_retard ? '⚠ ' : ''}${fmtDay(t.date_limite)}</span>`;
}
function debounce(fn, ms) { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; }

// Rafraîchissement automatique : appelle fn toutes les ms, sauf onglet masqué ou saisie en cours.
function autoRefresh(fn, ms = 15000) {
  setInterval(() => {
    if (document.hidden) return;
    const a = document.activeElement;
    if (a && ['INPUT', 'TEXTAREA', 'SELECT'].includes(a.tagName)) return;
    fn();
  }, ms);
  document.addEventListener('visibilitychange', () => { if (!document.hidden) fn(); });
}

// Petite notification temporaire
function toast(text) {
  let box = $('toasts');
  if (!box) { box = document.createElement('div'); box.id = 'toasts'; document.body.appendChild(box); }
  const el = document.createElement('div');
  el.className = 'toast';
  el.textContent = text;
  box.appendChild(el);
  setTimeout(() => el.remove(), 3000);
}

// Agrandissement d'une photo
function openLightbox(url) {
  const o = document.createElement('div');
  o.className = 'lightbox';
  o.innerHTML = `<img src="${escapeHtml(url)}" alt="Photo"><button type="button" aria-label="Fermer">✕</button>`;
  o.onclick = () => o.remove();
  document.body.appendChild(o);
}

// Téléchargement d'un fichier protégé par le jeton (le simple lien <a> n'enverrait pas l'en-tête Authorization)
async function downloadFile(path, fallbackName) {
  const res = await fetch(API_BASE + path, { headers: { Authorization: 'Bearer ' + localStorage.getItem('token') } });
  if (!res.ok) throw new Error('Export impossible (erreur ' + res.status + ')');
  const blob = await res.blob();
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = fallbackName;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

// --- Barre de navigation ---
function renderNav(active) {
  const u = getUser();
  const link = (href, id, label) =>
    `<a href="${href}" class="${active === id ? 'active' : ''}">${label}</a>`;
  $('nav').innerHTML = `
    <span class="brand">🔧 Diag-Sol</span>
    ${link('tickets.html', 'tickets', 'Tickets')}
    ${link('stats.html', 'stats', 'Statistiques')}
    ${u?.role === 'admin' ? link('admin.html', 'admin', 'Administration') : ''}
    <span class="spacer"></span>
    ${link('profile.html', 'profile', '👤 ' + escapeHtml(u?.nom || ''))}
    <span class="who">${ROLE_LABEL[u?.role] || ''}</span>
    <button onclick="logout()">Déconnexion</button>`;
}

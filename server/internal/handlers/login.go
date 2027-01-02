package handlers

import (
	"encoding/json"
	"html/template"
	"log/slog"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"

	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
	"gardrop-server/internal/webapp"
)

const firebaseSessionCookieDuration = 5 * 24 * time.Hour

func loginDestination(r *http.Request, isAdmin bool) string {
	if isAdmin {
		return "/admin"
	}
	if webapp.LandingDir() == "" {
		return "/"
	}
	if next := webapp.Destination(r.URL.Query().Get("next")); next != "" {
		return next
	}
	return "/app/"
}

func LoginPage(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Cache-Control", "private, no-store")
	// If already logged in, redirect to app (or admin dashboard for admins)
	if cookie, err := r.Cookie("gardrop_session"); err == nil && cookie.Value != "" {
		if user, ok := authmw.VerifyValue(cookie.Value); ok {
			http.Redirect(w, r, loginDestination(r, authmw.IsAdmin(user)), http.StatusFound)
			return
		}
	}

	renderLogin(w, r, legacyLogin, nil)
}

func (h *Handler) LoginPage(w http.ResponseWriter, r *http.Request) {
	if h.authMode != "firebase" {
		LoginPage(w, r)
		return
	}
	w.Header().Set("Cache-Control", "private, no-store")
	if h.identity != nil {
		if cookie, err := r.Cookie(authmw.FirebaseSessionCookieName); err == nil && cookie.Value != "" {
			if claims, vErr := h.identity.VerifySessionCookie(r.Context(), cookie.Value); vErr == nil && claims != nil {
				http.Redirect(w, r, loginDestination(r, authmw.IsAdmin(claims.UID)), http.StatusFound)
				return
			}
		}
	}

	var config map[string]any
	if err := json.Unmarshal([]byte(os.Getenv("FIREBASE_WEB_CONFIG")), &config); err != nil {
		config = nil
	}
	renderLogin(w, r, firebaseLogin, config)
}

var (
	legacyLogin   = template.Must(template.New("legacy").Parse(loginHTML))
	firebaseLogin = template.Must(template.New("firebase").Parse(firebaseLoginHTML))
)

func renderLogin(w http.ResponseWriter, r *http.Request, page *template.Template, config map[string]any) {
	query := r.URL.Query()
	english := query.Get("lang") == "en"
	signup := query.Get("mode") == "signup"
	other := url.Values{}
	if !signup {
		other.Set("mode", "signup")
	}
	if english {
		other.Set("lang", "en")
	}
	if next := query.Get("next"); webapp.Destination(next) != "" {
		other.Set("next", next)
	}
	switchURL := url.URL{Path: "/login", RawQuery: other.Encode()}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	if err := page.Execute(w, map[string]any{
		"English": english, "Signup": signup, "OtherMode": switchURL.String(),
		"Config": config, "Destination": loginDestination(r, false), "Routes": webapp.FlutterRoutes,
		"GA4ID": webapp.GA4MeasurementID(),
	}); err != nil {
		slog.Error("login.render", "error", err)
	}
}

func (h *Handler) SessionAPI(w http.ResponseWriter, r *http.Request) {
	if h.identity == nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusServiceUnavailable)
		w.Write([]byte(`{"error":"firebase auth not configured"}`))
		return
	}

	var req struct {
		IDToken string `json:"idToken"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.IDToken) == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(`{"error":"idToken required"}`))
		return
	}

	idToken := strings.TrimSpace(req.IDToken)
	claims, err := h.identity.VerifyIDToken(r.Context(), idToken)
	if err != nil || claims == nil || claims.UID == "" {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"invalid idToken"}`))
		return
	}

	sessionCookie, err := h.identity.CreateSessionCookie(r.Context(), idToken, firebaseSessionCookieDuration)
	if err != nil {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadGateway)
		json.NewEncoder(w).Encode(map[string]string{"error": "failed to create session cookie"})
		return
	}

	isAdmin := authmw.IsAdmin(claims.UID)
	if h.db != nil {
		role := "user"
		if isAdmin {
			role = "admin"
		}
		_ = database.UpsertUser(h.db, database.UserRecord{
			UID:         claims.UID,
			Email:       claims.Email,
			DisplayName: claims.DisplayName,
			Provider:    claims.Provider,
			Role:        role,
			LastSeenAt:  time.Now().UTC().Format(time.RFC3339),
		})
	}

	authmw.SetFirebaseSessionCookie(w, sessionCookie, int(firebaseSessionCookieDuration.Seconds()))
	h.RecordProductEvent(claims.UID, "auth", "server_web_login", "web", map[string]any{
		"provider": claims.Provider,
	})
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"ok":          true,
		"uid":         claims.UID,
		"user":        claims.UID,
		"email":       claims.Email,
		"displayName": claims.DisplayName,
		"provider":    claims.Provider,
		"isAdmin":     isAdmin,
	})
}

func LoginAPI(w http.ResponseWriter, r *http.Request) {
	var req struct {
		User string `json:"user"`
		Pass string `json:"pass"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "Bad request", http.StatusBadRequest)
		return
	}

	if !authmw.ValidateLogin(req.User, req.Pass) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnauthorized)
		w.Write([]byte(`{"error":"Geçersiz kullanıcı adı veya şifre"}`))
		return
	}

	authmw.SetSessionCookie(w, req.User)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"ok":      true,
		"user":    req.User,
		"token":   authmw.SignToken(req.User),
		"isAdmin": authmw.IsAdmin(req.User),
	})
}

func MeAPI(w http.ResponseWriter, r *http.Request) {
	user := authmw.UserFromContext(r)
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"user":    user,
		"isAdmin": authmw.IsAdmin(user),
	})
}

func (h *Handler) MeAPI(w http.ResponseWriter, r *http.Request) {
	uid := authmw.UserFromContext(r)
	claims := authmw.ClaimsFromContext(r)

	displayName := ""
	email := ""
	provider := ""
	plan := "free"

	if claims != nil {
		displayName = claims.DisplayName
		email = claims.Email
		provider = claims.Provider
	}
	if h.db != nil && uid != "" {
		if u, err := database.GetUser(h.db, uid); err == nil && u != nil {
			if u.DisplayName != "" {
				displayName = u.DisplayName
			}
			if u.Email != "" {
				email = u.Email
			}
			if u.Provider != "" {
				provider = u.Provider
			}
			if u.Plan != "" {
				plan = u.Plan
			}
		}
	}

	totalCredits := 0
	if h.billing != nil && uid != "" {
		if st, err := h.billing.GetStatus(r.Context(), uid, email); err == nil {
			if st.Plan != "" {
				plan = st.Plan
			}
			totalCredits = st.TotalCredits
		}
	}

	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(map[string]any{
		"uid":          uid,
		"user":         uid,
		"displayName":  displayName,
		"email":        email,
		"provider":     provider,
		"plan":         plan,
		"totalCredits": totalCredits,
		"isAdmin":      authmw.IsAdmin(uid),
	})
}

func LogoutAPI(w http.ResponseWriter, r *http.Request) {
	authmw.ClearSessionCookie(w)
	authmw.ClearFirebaseSessionCookie(w)
	http.Redirect(w, r, "/login", http.StatusFound)
}

// A redirect from /app/#/outfits keeps its fragment in the browser. It is
// never sent to Go, so check it against the same routes after signing in.
const loginRedirectJS = `
function signedInURL(isAdmin) {
  if (isAdmin) return '/admin';
  const target = {{.Destination}};
  const fragment = window.location.hash.slice(1).replace(/^(\/[^?]+)\/(?=\?|$)/, '$1');
  const routes = {{.Routes}};
  if (target.startsWith('/app/') && !target.includes('#') && routes.includes(fragment.split('?')[0])) {
    return target + '#' + fragment;
  }
  return target;
}
`

const firebaseLoginHTML = `<!DOCTYPE html>
<html lang="{{if .English}}en{{else}}tr{{end}}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ruella — {{if .English}}{{if .Signup}}Sign up{{else}}Sign in{{end}}{{else}}{{if .Signup}}Kayıt ol{{else}}Giriş yap{{end}}{{end}}</title>
{{if .GA4ID}}<script>window.__RUELLA_GA_ID__={{.GA4ID}};window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments);}gtag('js',new Date());gtag('config',{{.GA4ID}},{send_page_view:true,allow_google_signals:false,allow_ad_personalization_signals:false,anonymize_ip:true});</script><script async src="https://www.googletagmanager.com/gtag/js?id={{.GA4ID}}"></script>{{end}}
<style>
* { box-sizing: border-box; margin: 0; padding: 0; }
body {
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  background: #FAF8F4;
  color: #1A1918;
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px;
}
.card {
  background: #FFFFFF;
  border: 1px solid #E6E2DA;
  border-radius: 8px;
  padding: 40px 32px;
  width: 100%;
  max-width: 380px;
  text-align: center;
}
h1 { font-family: Georgia, serif; font-size: 32px; font-weight: 500; letter-spacing: -0.5px; margin-bottom: 6px; }
.mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 11px; letter-spacing: 0.12em; text-transform: uppercase; color: #78716A; margin-bottom: 28px; }
.btn {
  width: 100%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  padding: 13px 18px;
  border: 1px solid #1A1918;
  border-radius: 6px;
  background: #1A1918;
  color: #FAF8F4;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
}
.btn:hover { background: #2D2A26; }
.btn:disabled { opacity: 0.55; cursor: not-allowed; }
.error { color: #A63A3A; margin-top: 16px; font-size: 13px; display: none; }
.note { color: #645D56; margin-top: 20px; font-size: 12px; line-height: 1.5; }
.help { font-size: 14px; }
a { color: inherit; text-underline-offset: 3px; }
</style>
</head>
<body>
<div class="card">
  <h1>Ruella</h1>
  <p class="mono" lang="en">Personal Digital Wardrobe</p>
  <p class="lead" style="font-family: Georgia, serif; font-style: italic; color: #6E675F; margin-bottom: 24px; font-size: 16px;">{{if .English}}Rediscover your wardrobe.{{else}}Dolabını yeniden keşfet.{{end}}</p>
  <button class="btn" id="googleBtn" type="button">
    {{if .English}}{{if .Signup}}Sign up with Google{{else}}Sign in with Google{{end}}
    {{else}}{{if .Signup}}Google ile Kayıt Ol{{else}}Google ile Giriş Yap{{end}}{{end}}
  </button>
  <p class="error" role="alert" id="err"></p>
  <p class="note help">
    {{if .English}}
      Your first Google sign-in creates your Ruella account. Use the same Google account to sign in again.
    {{else}}
      Google ile ilk girişinde Ruella hesabın oluşturulur. Daha sonra aynı Google hesabıyla giriş yapabilirsin.
    {{end}}
  </p>
  <p class="note help">
    {{if .English}}
      {{if .Signup}}Already have an account? <a id="switch" href="{{.OtherMode}}">Sign in</a>
      {{else}}New to Ruella? <a id="switch" href="{{.OtherMode}}">Sign up</a>{{end}}
    {{else}}
      {{if .Signup}}Zaten hesabın var mı? <a id="switch" href="{{.OtherMode}}">Giriş yap</a>
      {{else}}Ruella’da yeni misin? <a id="switch" href="{{.OtherMode}}">Kayıt ol</a>{{end}}
    {{end}}
  </p>
  <p class="note">
    <a href="/privacy">{{if .English}}Privacy Policy{{else}}Gizlilik Politikası{{end}}</a> ·
    <a href="/terms">{{if .English}}Terms of Use{{else}}Kullanım Koşulları{{end}}</a> ·
    <a href="/delete-account">{{if .English}}Delete Account{{else}}Hesap Silme{{end}}</a>
  </p>
</div>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-auth-compat.js"></script>
<script>
` + loginRedirectJS + `
document.getElementById('switch').hash = window.location.hash;
const firebaseConfig = {{.Config}};
const english = {{.English}};
const isSignup = {{.Signup}};
const btn = document.getElementById('googleBtn');
const err = document.getElementById('err');
const showErr = (msg) => { err.textContent = msg; err.style.display = 'block'; };

function readUtmCookie() {
  try {
    const m = document.cookie.match(/(?:^|;\s*)ruella_utm=([^;]+)/);
    return m ? JSON.parse(decodeURIComponent(m[1])) : {};
  } catch { return {}; }
}
function readAnonId() {
  try {
    let id = localStorage.getItem('ruella.anonId.v1');
    if (!id) {
      id = (crypto && crypto.randomUUID) ? crypto.randomUUID() : String(Date.now()) + '-' + Math.random().toString(36).slice(2);
      localStorage.setItem('ruella.anonId.v1', id);
    }
    return id;
  } catch { return ''; }
}
function trackAuth(name, props) {
  try {
    if (location.hostname === '127.0.0.1' || location.hostname === 'localhost') return;
    if (typeof window.gtag === 'function') window.gtag('event', name, props || {});
    const utm = readUtmCookie();
    const payload = JSON.stringify({
      events: [{
        eventName: name,
        category: 'auth',
        anonId: readAnonId(),
        platform: 'web',
        locale: english ? 'en' : 'tr',
        screen: isSignup ? 'signup' : 'login',
        props: props || {},
        utmSource: utm.utm_source || '',
        utmMedium: utm.utm_medium || '',
        utmCampaign: utm.utm_campaign || '',
        referrer: utm.referrer || '',
        createdAt: new Date().toISOString()
      }]
    });
    if (navigator.sendBeacon) {
      navigator.sendBeacon('/api/analytics/public', new Blob([payload], { type: 'application/json' }));
    } else {
      fetch('/api/analytics/public', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: payload, keepalive: true }).catch(() => {});
    }
  } catch {}
}
trackAuth(isSignup ? 'signup_page_viewed' : 'login_page_viewed', { mode: isSignup ? 'signup' : 'login' });

if (!firebaseConfig || !window.firebase || !firebase.auth) {
  btn.disabled = true;
  showErr(english ? 'Google sign-in is temporarily unavailable.' : 'Google ile giriş şu anda kullanılamıyor.');
} else {
  firebase.initializeApp(firebaseConfig);
  firebase.auth().languageCode = english ? 'en' : 'tr';
  btn.onclick = async () => {
    btn.disabled = true;
    err.style.display = 'none';
    trackAuth('login_started', { provider: 'google', mode: isSignup ? 'signup' : 'login' });
    try {
      const provider = new firebase.auth.GoogleAuthProvider();
      const cred = await firebase.auth().signInWithPopup(provider);
      const idToken = await cred.user.getIdToken();
      const res = await fetch('/api/session', {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({ idToken })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        trackAuth('login_failed', { provider: 'google', reason: 'session_' + res.status });
        showErr(english ? 'Could not start your session. Please try again.' : 'Oturum oluşturulamadı. Lütfen tekrar dene.');
        btn.disabled = false;
        return;
      }
      trackAuth('login_succeeded', { provider: 'google', mode: isSignup ? 'signup' : 'login' });
      window.location.href = signedInURL(data.isAdmin);
    } catch (e) {
      trackAuth('login_failed', { provider: 'google', reason: (e && e.code) ? String(e.code).slice(0, 60) : 'popup_error' });
      showErr(english ? 'Google sign-in failed. Please try again.' : 'Google girişi başarısız. Lütfen tekrar dene.');
      btn.disabled = false;
    }
  };
}
</script>
</body>
</html>`

const loginHTML = `<!DOCTYPE html>
<html lang="{{if .English}}en{{else}}tr{{end}}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ruella — {{if .English}}Sign in{{else}}Giriş{{end}}</title>
<style>
* { box-sizing: border-box; margin: 0; padding: 0; }
body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; background: #1e1e2e; color: #cdd6f4; min-height: 100vh; display: flex; align-items: center; justify-content: center; }
.card { background: #313244; border-radius: 16px; padding: 40px; width: 100%; max-width: 360px; box-shadow: 0 8px 32px rgba(0,0,0,0.3); }
h1 { text-align: center; margin-bottom: 8px; font-size: 24px; color: #cba6f7; }
.subtitle { text-align: center; color: #a6adc8; margin-bottom: 32px; font-size: 14px; }
label { display: block; margin-bottom: 6px; font-size: 14px; color: #bac2de; }
input { width: 100%; padding: 12px; border: 1px solid #45475a; border-radius: 8px; background: #1e1e2e; color: #cdd6f4; font-size: 16px; margin-bottom: 16px; outline: none; }
input:focus { border-color: #cba6f7; }
button { width: 100%; padding: 14px; border: none; border-radius: 8px; background: #cba6f7; color: #1e1e2e; font-size: 16px; font-weight: 600; cursor: pointer; }
button:hover { background: #b4befe; }
button:disabled { opacity: 0.5; cursor: not-allowed; }
.error { color: #f38ba8; text-align: center; margin-top: 12px; font-size: 14px; display: none; }
</style>
</head>
<body>
<div class="card">
  <h1>Ruella</h1>
  <p class="subtitle">{{if .English}}Sign in{{else}}Giriş yap{{end}}</p>
  <form id="f">
    <label for="user">{{if .English}}Username{{else}}Kullanıcı{{end}}</label>
    <input id="user" name="user" autocomplete="username" required autofocus>
    <label for="pass">{{if .English}}Password{{else}}Şifre{{end}}</label>
    <input id="pass" name="pass" type="password" autocomplete="current-password" required>
    <button type="submit">{{if .English}}Sign in{{else}}Giriş{{end}}</button>
    <p class="error" id="err"></p>
  </form>
</div>
<script>
` + loginRedirectJS + `
const english = {{.English}};
document.getElementById('f').onsubmit = async (e) => {
  e.preventDefault();
  const btn = e.target.querySelector('button');
  const err = document.getElementById('err');
  btn.disabled = true;
  err.style.display = 'none';
  try {
    const res = await fetch('/api/login', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({user: document.getElementById('user').value, pass: document.getElementById('pass').value})
    });
    if (res.ok) { const d = await res.json(); window.location.href = signedInURL(d.isAdmin); }
    else { const d = await res.json(); err.textContent = english ? 'Invalid username or password.' : d.error; err.style.display = 'block'; }
  } catch(x) { err.textContent = english ? 'Connection error' : 'Bağlantı hatası'; err.style.display = 'block'; }
  btn.disabled = false;
};
</script>
</body>
</html>`

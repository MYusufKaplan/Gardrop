package handlers

import (
	"encoding/json"
	"net/http"
	"os"
	"strings"
	"time"

	"gardrop-server/internal/database"
	authmw "gardrop-server/internal/middleware"
)

const firebaseSessionCookieDuration = 5 * 24 * time.Hour

func LoginPage(w http.ResponseWriter, r *http.Request) {
	// If already logged in, redirect to app (or admin dashboard for admins)
	if cookie, err := r.Cookie("gardrop_session"); err == nil && cookie.Value != "" {
		if user, ok := authmw.VerifyValue(cookie.Value); ok {
			if authmw.IsAdmin(user) {
				http.Redirect(w, r, "/admin", http.StatusFound)
			} else {
				http.Redirect(w, r, "/", http.StatusFound)
			}
			return
		}
	}

	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Write([]byte(loginHTML))
}

func (h *Handler) LoginPage(w http.ResponseWriter, r *http.Request) {
	if h.authMode != "firebase" {
		LoginPage(w, r)
		return
	}
	if h.identity != nil {
		if cookie, err := r.Cookie(authmw.FirebaseSessionCookieName); err == nil && cookie.Value != "" {
			if claims, vErr := h.identity.VerifySessionCookie(r.Context(), cookie.Value); vErr == nil && claims != nil {
				if authmw.IsAdmin(claims.UID) {
					http.Redirect(w, r, "/admin", http.StatusFound)
				} else {
					http.Redirect(w, r, "/", http.StatusFound)
				}
				return
			}
		}
	}

	rawCfg := strings.TrimSpace(os.Getenv("FIREBASE_WEB_CONFIG"))
	validCfg := ""
	if rawCfg != "" {
		var tmp map[string]any
		if json.Unmarshal([]byte(rawCfg), &tmp) == nil {
			b, _ := json.Marshal(tmp)
			validCfg = string(b)
		}
	}
	page := strings.Replace(firebaseLoginHTML, "__FIREBASE_WEB_CONFIG__", validCfg, 1)
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Write([]byte(page))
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

const firebaseLoginHTML = `<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ruella — Giriş</title>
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
.note { color: #78716A; margin-top: 20px; font-size: 12px; line-height: 1.5; }
</style>
</head>
<body>
<div class="card">
  <h1>Ruella</h1>
  <p class="mono">Atelier · Yönetim Girişi</p>
  <button class="btn" id="googleBtn" type="button">Google ile Giriş Yap</button>
  <p class="error" id="err"></p>
  <p class="note">Yalnızca yetkili Google hesapları yönetim paneline erişebilir.</p>
</div>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-auth-compat.js"></script>
<script>
const firebaseConfig = __FIREBASE_WEB_CONFIG__ || null;
const btn = document.getElementById('googleBtn');
const err = document.getElementById('err');
const showErr = (msg) => { err.textContent = msg; err.style.display = 'block'; };

if (!firebaseConfig) {
  btn.disabled = true;
  showErr('Firebase web yapılandırması (FIREBASE_WEB_CONFIG) eksik.');
} else {
  firebase.initializeApp(firebaseConfig);
  btn.onclick = async () => {
    btn.disabled = true;
    err.style.display = 'none';
    try {
      const provider = new firebase.auth.GoogleAuthProvider();
      const cred = await firebase.auth.signInWithPopup(provider);
      const idToken = await cred.user.getIdToken();
      const res = await fetch('/api/session', {
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: JSON.stringify({ idToken })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        showErr(data.error || ('Oturum oluşturulamadı (HTTP ' + res.status + ')'));
        btn.disabled = false;
        return;
      }
      window.location.href = data.isAdmin ? '/admin' : '/';
    } catch (e) {
      showErr((e && e.message) ? e.message : 'Google girişi başarısız.');
      btn.disabled = false;
    }
  };
}
</script>
</body>
</html>`

const loginHTML = `<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ruella — Giriş</title>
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
  <p class="subtitle">Giriş yap</p>
  <form id="f">
    <label for="user">Kullanıcı</label>
    <input id="user" name="user" autocomplete="username" required autofocus>
    <label for="pass">Şifre</label>
    <input id="pass" name="pass" type="password" autocomplete="current-password" required>
    <button type="submit">Giriş</button>
    <p class="error" id="err"></p>
  </form>
</div>
<script>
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
    if (res.ok) { const d = await res.json(); window.location.href = d.isAdmin ? '/admin' : '/'; }
    else { const d = await res.json(); err.textContent = d.error; err.style.display = 'block'; }
  } catch(x) { err.textContent = 'Bağlantı hatası'; err.style.display = 'block'; }
  btn.disabled = false;
};
</script>
</body>
</html>`

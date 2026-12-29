package handlers

import (
	"encoding/json"
	"net/http"

	authmw "gardrop-server/internal/middleware"
)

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

func LogoutAPI(w http.ResponseWriter, r *http.Request) {
	authmw.ClearSessionCookie(w)
	http.Redirect(w, r, "/login", http.StatusFound)
}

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

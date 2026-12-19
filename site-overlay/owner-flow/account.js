const $ = (selector) => document.querySelector(selector);
const TOKEN_KEY = "moonAccessToken";
const statusEl = $("#accountStatus");

(function installMoonIdentityStyles() {
  if (document.getElementById("moonIdentityStyles")) return;
  const style = document.createElement("style");
  style.id = "moonIdentityStyles";
  style.textContent = `
    #moonIdentityCard{display:flex;align-items:center;gap:15px;padding:17px;margin:0 0 18px;border:1px solid rgba(167,139,250,.32);border-radius:18px;background:linear-gradient(125deg,#2c2351,#17172f 70%,#10223a);color:#f4f0ff}
    #moonIdentityAvatar{width:62px;height:62px;flex:0 0 62px;display:grid;place-items:center;border-radius:17px;background:linear-gradient(145deg,#9b72ff,#376dd8);font-size:25px;font-weight:800;box-shadow:0 8px 26px #05051066}
    #moonIdentityMeta{min-width:0;flex:1}
    #moonIdentityLabel{font-size:10px;letter-spacing:.16em;color:#c4b5fd;font-weight:800}
    #moonIdentityName{font-size:19px;font-weight:800;overflow-wrap:anywhere;margin-top:3px}
    #moonIdentityId{font-size:11px;color:#b9b1d0;margin-top:3px}
    #moonIdentityLinks{display:flex;gap:9px;flex-wrap:wrap;margin-top:10px}
    #moonIdentityLinks a{display:inline-block;padding:7px 10px;border-radius:9px;background:#ffffff16;border:1px solid #ffffff24;color:#eee9ff;text-decoration:none;font-size:12px}
  `;
  document.head.append(style);
})();

function renderMoonIdentity(user) {
  const root = $("#accountProfile");
  if (!root || !user) return;
  let card = $("#moonIdentityCard");
  if (!card) {
    card = document.createElement("section");
    card.id = "moonIdentityCard";
    const avatar = document.createElement("div");
    avatar.id = "moonIdentityAvatar";
    const meta = document.createElement("div");
    meta.id = "moonIdentityMeta";
    const label = document.createElement("div");
    label.id = "moonIdentityLabel";
    label.textContent = "MOON PLAYER ID";
    const name = document.createElement("div");
    name.id = "moonIdentityName";
    const id = document.createElement("div");
    id.id = "moonIdentityId";
    const links = document.createElement("div");
    links.id = "moonIdentityLinks";
    const catalog = document.createElement("a");
    catalog.href = "/catalog/";
    catalog.textContent = "Moon Catalog";
    const profile = document.createElement("a");
    profile.href = "/account/";
    profile.textContent = "Профиль";
    links.append(catalog, profile);
    meta.append(label, name, id, links);
    card.append(avatar, meta);
    root.prepend(card);
  }
  const username = String(user.username || "Moon Player");
  $("#moonIdentityAvatar").textContent = username.trim().charAt(0).toUpperCase() || "☾";
  $("#moonIdentityName").textContent = username;
  const shortId = String(user.id || "").replace(/[^a-z0-9]/gi, "").slice(0, 10).toUpperCase();
  $("#moonIdentityId").textContent = shortId ? "Moon ID · " + shortId : "Moon ID";
}
const setStatus = (message, error = false) => {
  statusEl.textContent = message;
  statusEl.style.color = error ? "#ff9baf" : "#8ee2c1";
};
const token = () => sessionStorage.getItem(TOKEN_KEY) || "";
const headers = () => token() ? { Authorization: `Bearer ${token()}` } : {};

function setMode(mode) {
  const register = mode === "register";
  $("#loginForm").classList.toggle("hidden", register);
  $("#registerForm").classList.toggle("hidden", !register);
  document.querySelectorAll(".admin-tabs button").forEach((button) => button.classList.toggle("active", button.dataset.mode === mode));
}

document.querySelector(".admin-tabs").addEventListener("click", (event) => {
  const button = event.target.closest("button[data-mode]");
  if (button) setMode(button.dataset.mode);
});

async function request(path, body) {
  const response = await fetch(path, {
    method: "POST",
    credentials: "same-origin",
    headers: { "Content-Type": "application/json", ...headers() },
    body: JSON.stringify(body)
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.message || data.error || `HTTP ${response.status}`);
  return data;
}

function renderProfile(user) {
  renderMoonIdentity(user);
  $("#accountForms").classList.add("hidden");
  $("#accountProfile").classList.remove("hidden");
  $("#profileName").textContent = user.username;
  $("#profileRole").textContent = user.creator_badge ? "Создатель · подтверждённый Minecraft NaLune" : (user.role_label || "Пользователь");
  const minecraftLines = [];
  if (user.minecraft_username) {
    minecraftLines.push(user.minecraft_verified
      ? `Microsoft Minecraft: ${user.minecraft_username} · подтверждён`
      : `Minecraft: ${user.minecraft_username} · не подтверждён`);
  }
  if (user.offline_minecraft_username) {
    minecraftLines.push(`Офлайн-профиль: ${user.offline_minecraft_username} · без проверки Microsoft`);
  }
  $("#profileMinecraft").textContent = minecraftLines.length
    ? minecraftLines.join(" · ")
    : "Minecraft: не привязан (можно привязать офлайн-профиль или Microsoft отдельно)";
  $("#profileSince").textContent = user.created_at ? `Регистрация: ${new Date(user.created_at).toLocaleDateString("ru-RU")}` : "";
  $("#adminLink").classList.toggle("hidden", !user.permissions?.admin_console);
  setStatus("Сеанс активен.");
}

async function loadProfile() {
  try {
    const response = await fetch("/api/auth/me", { headers: headers(), credentials: "same-origin" });
    const data = await response.json().catch(() => ({}));
    if (!response.ok || !data.authenticated || !data.user) throw new Error("Войди или зарегистрируй Moon Account.");
    renderProfile(data.user);
  } catch (error) {
    sessionStorage.removeItem(TOKEN_KEY);
    $("#accountForms").classList.remove("hidden");
    $("#accountProfile").classList.add("hidden");
    setStatus(error.message || "Сеанс не найден.");
  }
}

$("#loginForm").addEventListener("submit", async (event) => {
  event.preventDefault();
  const button = event.submitter;
  button.disabled = true;
  setStatus("Проверяем данные…");
  try {
    const data = await request("/api/auth/login", {
      username: $("#loginUsername").value.trim(),
      password: $("#loginPassword").value
    });
    sessionStorage.setItem(TOKEN_KEY, data.access_token);
    $("#loginPassword").value = "";
    renderProfile(data.user);
  } catch (error) {
    setStatus(error.message, true);
  } finally {
    button.disabled = false;
  }
});

$("#registerForm").addEventListener("submit", async (event) => {
  event.preventDefault();
  const button = event.submitter;
  button.disabled = true;
  setStatus("Создаём аккаунт…");
  try {
    const data = await request("/api/auth/register", {
      username: $("#registerUsername").value.trim(),
      password: $("#registerPassword").value
    });
    sessionStorage.setItem(TOKEN_KEY, data.access_token);
    $("#registerPassword").value = "";
    renderProfile(data.user);
  } catch (error) {
    setStatus(error.message, true);
  } finally {
    button.disabled = false;
  }
});

$("#logoutButton").addEventListener("click", async () => {
  try { await request("/api/auth/logout", {}); } catch { /* Local session is cleared regardless. */ }
  sessionStorage.removeItem(TOKEN_KEY);
  $("#accountForms").classList.remove("hidden");
  $("#accountProfile").classList.add("hidden");
  setStatus("Ты вышел из аккаунта.");
});

loadProfile();

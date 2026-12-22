import { addSample, draw, lastSample } from "./resources.js";
import { state, data, ingest, address, url } from "./model.js";
import { $, icon, esc, time, memory, metrics, chart, render } from "./ui.js";
let busy = false,
  closed = false,
  paused = false,
  timer,
  rows = [];
const dialog = $("dialog");
const token = location.hash.slice(1) || sessionStorage.getItem("runmen");
if (token) sessionStorage.setItem("runmen", token);
history.replaceState(null, "", "/");
document.querySelectorAll("[data-icon]").forEach((el) => {
  el.insertAdjacentHTML("afterbegin", icon(el.dataset.icon));
  if (el.title) el.setAttribute("aria-label", el.title);
});
function message(text) {
  $("#toast").textContent = text;
  $("#toast").hidden = false;
  clearTimeout(message.timer);
  message.timer = setTimeout(() => ($("#toast").hidden = true), 3800);
}
async function api(path, body) {
  const res = await fetch("/" + path, {
    method: body ? "POST" : "GET",
    headers: {
      Authorization: "Bearer " + token,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
  if (!res.ok)
    throw Error(
      res.status === 409
        ? "Jarayon yoki portlar o‘zgardi, yoxud ruxsat yo‘q. Qayta tekshiring."
        : res.status === 503
          ? "Portlar o‘qilmadi. ps va lsof ruxsatlarini tekshiring."
          : "Runmen’ni qayta oching.",
    );
  if (res.status === 200) return res.json();
}
function modal(title, content, action, accept) {
  dialog.innerHTML =
    '<h2 id="dialogTitle">' +
    title +
    "</h2>" +
    content +
    '<div class="group"><button class="btn" id="cancel">' +
    (accept ? "Bekor qilish" : "Yopish") +
    "</button>" +
    (accept
      ? '<button class="btn danger" id="confirm">' + action + "</button>"
      : "") +
    "</div>";
  $("#cancel").onclick = () => dialog.close();
  if (accept)
    $("#confirm").onclick = async () => {
      dialog.close();
      try {
        await accept();
      } catch (e) {
        message(
          e instanceof TypeError ? "Runmen bilan aloqa uzildi" : e.message,
        );
        refresh();
      }
    };
  dialog.showModal();
  $("#cancel").focus();
}
function confirmStop(p) {
  const list = (p.Sockets || [])
    .map((s) => esc(s.Protocol + " " + address(s)))
    .join("<br>");
  modal(
    "Jarayon to‘xtatilsinmi?",
    "<p><b>" +
      esc(p.Name) +
      "</b> · PID " +
      p.PID +
      "</p>" +
      (p.Directory ? "<p>" + esc(p.Directory) + "</p>" : "") +
      "<p>Boshlangan vaqt · " +
      esc(p.Start) +
      "</p>" +
      (list ? "<pre>" + list + "</pre>" : "") +
      "<p>Butun jarayonga SIGTERM yuboriladi. Uning barcha ulanishlari uzilishi va saqlanmagan ish yo‘qolishi mumkin.</p>",
    "To‘xtatish",
    async () => {
      await api("stop", { ID: p.ID, Confirm: true });
      message("SIGTERM yuborildi · PID " + p.PID);
      setTimeout(refresh, 700);
    },
  );
}
$("#help").onclick = () =>
  modal(
    "Runmen haqida",
    "<p>Localhost bo‘limi mahalliy HTTP va HTTPS serverlarini ko‘rsatadi. Runmen ularni HEAD so‘rovi bilan tekshiradi. Developer Mode barcha ko‘rinadigan portlar va jarayonlarni chiqaradi. * barcha interfeyslarni bildiradi. Tashqaridan ulanish imkoniyati xavfsizlik devoriga ham bog‘liq.</p><p>↗ aniqlangan protokol bilan ochadi. Noma’lum TCP portlari uchun HTTP, 443 va 8443 uchun HTTPS tanlanadi. Hamma portlarda veb-sahifa mavjud emas.</p><p>macOS ayrim soketlarni yashirishi mumkin. Qulf belgisi himoyalangan jarayonni bildiradi. SIGTERM so‘rovini dastur rad qilishi mumkin.</p><p>Ma’lumotlar Mac’da qoladi. Brauzer yopilgach, Runmen taxminan 10 daqiqada o‘chadi.</p>",
  );
$("#quit").onclick = () =>
  modal(
    "Runmen yopilsinmi?",
    "<p>Kuzatuv tugaydi va sessiya tarixi tozalanadi. Boshqa jarayonlar ishlashda davom etadi.</p>",
    "Chiqish",
    async () => {
      await api("quit", {});
      closed = true;
      clearInterval(timer);
      sessionStorage.removeItem("runmen");
      document.body.innerHTML =
        '<main class="done"><h1>Runmen yopildi</h1>Bu oynani yopishingiz mumkin.</main>';
    },
  );
function update(reset = false) {
  if (reset) {
    state.page = 0;
    $(".scroll").scrollTop = 0;
  }
  rows = render();
}
function filters() {
  const choices = state.developer
    ? ["Hammasi", "TCP", "UDP"]
    : ["Hammasi", "HTTP", "HTTPS"];
  $("#protocol").innerHTML = choices
    .map((p) => `<button aria-pressed="${state.protocol === p}">${p}</button>`)
    .join("");
}
function clear() {
  state.query = "";
  state.scope = "all";
  state.protocol = "Hammasi";
  $("#query").value = "";
  $("#scope").value = "all";
  filters();
  update(true);
}
function switchTab(n) {
  if (!state.developer && n === 1) return;
  const changed = (n === 3) !== (state.tab === 3);
  const tabs = [
    state.developer ? ["Network", "Portlar"] : ["Globe", "Localhost"],
    ["Layers", "Jarayonlar"],
    ["History", "Portlar tarixi"],
    ["Activity", "Resurslar"],
  ];
  Object.assign(state, {
    tab: n,
    sort: ["port", "ram", "at"][n],
    direction: n === 0 ? 1 : -1,
  });
  $("nav").innerHTML = tabs
    .map(([img, label], i) =>
      !state.developer && i === 1
        ? ""
        : `<button data-tab="${i}" aria-pressed="${n === i}">${icon(img)}${label}</button>`,
    )
    .join("");
  $("#title").textContent = tabs[n][1];
  document.title = "Runmen · " + tabs[n][1];
  for (const selector of [".search", "#metrics", ".panel"])
    $(selector).hidden = n === 3;
  $("#resources").hidden = n !== 3;
  if (changed) {
    $("#error").hidden = true;
    status();
    if (!paused) refresh();
  }
  if (n === 3) {
    draw();
    return;
  }
  $("#listTitle").textContent = [
    state.developer ? "Band portlar" : "Veb-serverlar",
    "Faol jarayonlar",
    "Hodisalar",
  ][n];
  $(".filters").hidden = n === 1;
  $("#scope").hidden = !state.developer;
  clear();
}
$("#developer").onclick = () => {
  state.developer = !state.developer;
  $("#developer").setAttribute("aria-checked", state.developer);
  switchTab(0);
  metrics();
};
$("nav").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) switchTab(+b.dataset.tab);
};
$("#metrics").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) modal(...chart(+b.dataset.chart));
};
$("thead").onclick = (e) => {
  const k = e.target.closest("button")?.dataset.sort;
  if (k) {
    state.direction = state.sort === k ? -state.direction : 1;
    state.sort = k;
    update(true);
    $(`[data-sort="${k}"]`).focus();
  }
};
$("#protocol").onclick = (e) => {
  if (e.target.matches("button")) {
    state.protocol = e.target.textContent;
    filters();
    update(true);
  }
};
$("#scope").onchange = (e) => {
  state.scope = e.target.value;
  update(true);
};
$("#query").oninput = (e) => {
  state.query = e.target.value.trim().toLowerCase();
  update(true);
};
$("#empty").onclick = (e) => {
  if (e.target.id === "reset") clear();
};
$("#prev").onclick = () => {
  state.page--;
  update();
  $(".scroll").scrollTop = 0;
};
$("#next").onclick = () => {
  state.page++;
  update();
  $(".scroll").scrollTop = 0;
};
$("tbody").onclick = async (e) => {
  const btn = e.target.closest("button");
  if (!btn) return;
  const { p, s, at } = rows[btn.closest("tr").dataset.index];
  switch (btn.dataset.action) {
    case "details": {
      const details = [
        ["PID", p.PID],
        ["Boshlangan vaqt", p.Start],
        ["CPU", p.CPU.toFixed(1) + "%"],
        ["Xotira", memory(p.KB)],
        ["Ish papkasi", p.Directory || "—"],
      ];
      const list = (p.Sockets || [])
        .map((x) => esc(x.Protocol + "  " + address(x)))
        .join("<br>");
      modal(
        esc(p.Name),
        (at ? "<p>Tarix · " + time(at) + "</p>" : "") +
          "<dl>" +
          details
            .map(([key, v]) => "<dt>" + key + "</dt><dd>" + esc(v) + "</dd>")
            .join("") +
          "</dl>" +
          (list ? "<pre>" + list + "</pre>" : ""),
      );
      break;
    }
    case "stop":
      if (p.CanStop) confirmStop(p);
      break;
    case "open":
      window.open(url(s), "_blank", "noopener,noreferrer");
      break;
    case "copy":
      try {
        await navigator.clipboard.writeText(
          s.Protocol === "TCP" ? url(s) : address(s),
        );
        message("Manzil nusxalandi");
      } catch {
        message("Nusxalab bo‘lmadi");
      }
  }
};
const root = document.documentElement;
root.dataset.theme = sessionStorage.getItem("theme") || "auto";
$("#settings").onclick = () => {
  modal(
    "Sozlamalar",
    `<p>Ko‘rinish</p><div id="appearance">${[
      ["auto", "Monitor", "Tizim"],
      ["light", "Sun", "Yorug‘"],
      ["dark", "Moon", "Tungi"],
    ]
      .map(
        ([key, img, name]) =>
          `<button data-theme="${key}" aria-pressed="${root.dataset.theme === key}">${icon(img)}${name}</button>`,
      )
      .join(
        "",
      )}</div><p>Tezkor tugmalar</p><dl><dt>Qidirish</dt><dd>⌘ K yoki /</dd><dt>Yangilash</dt><dd>R</dd><dt>Oynani yopish</dt><dd>Esc</dd></dl><p>Sozlamalar shu brauzer sahifasida saqlanadi.</p>`,
  );
  $("#appearance").onclick = (e) => {
    const target = e.target.closest("button");
    if (!target) return;
    root.dataset.theme = target.dataset.theme;
    sessionStorage.setItem("theme", root.dataset.theme);
    for (const b of $("#appearance").children)
      b.setAttribute("aria-pressed", b === target);
  };
};
function status() {
  const failed = !$("#error").hidden;
  $("#live").className = paused || failed ? "idle" : "";
  $("#live").textContent = failed ? "Uzildi" : paused ? "Pauzada" : "Jonli";
  const stamp = state.tab === 3 ? lastSample() : data.updated;
  $("#stamp").textContent = stamp
    ? "Yangilandi · " + time(stamp)
    : paused
      ? "Pauzada"
      : "Ulanmoqda…";
  $("#pause").title = paused ? "Davom etish" : "Pauza";
  $("#pause").setAttribute("aria-label", $("#pause").title);
  $("#pause").innerHTML = icon(paused ? "Play" : "Pause");
}
async function refresh() {
  if (busy || closed) return;
  const observing = state.tab === 3;
  busy = true;
  $("#refresh").classList.add("spin");
  try {
    const snapshot = await api(observing ? "resources" : "snapshot");
    if (closed) return;
    if (observing !== (state.tab === 3)) return;
    if (observing) {
      addSample(snapshot, +$("#interval").value);
      $("#error").hidden = true;
      if (snapshot.CPU == null && snapshot.AppCPU == null)
        setTimeout(() => {
          if (
            !closed &&
            !paused &&
            !document.hidden &&
            state.tab === 3 &&
            !dialog.open
          )
            refresh();
        }, 1100);
      return;
    }
    ingest(snapshot);
    $("#error").hidden = true;
    metrics();
    update();
  } catch (e) {
    if (closed) return;
    $("#error").hidden = false;
    $("#error").textContent =
      "Yangilanmadi. " +
      (e instanceof TypeError ? "Runmen’ni qayta oching." : e.message);
  } finally {
    busy = false;
    if (!closed) {
      status();
      $("#refresh").classList.remove("spin");
      if (observing !== (state.tab === 3) && !paused && !document.hidden)
        refresh();
    }
  }
}
function schedule() {
  clearInterval(timer);
  sessionStorage.setItem("interval", $("#interval").value);
  timer = setInterval(
    () => {
      if (!paused && !document.hidden && !dialog.open) refresh();
    },
    +$("#interval").value * 1000,
  );
}
$("#interval").value = sessionStorage.getItem("interval") || "5";
$("#interval").onchange = schedule;
$("#refresh").onclick = refresh;
$("#pause").onclick = () => {
  paused = !paused;
  status();
  if (!paused) refresh();
};
document.onkeydown = (e) => {
  if (closed || dialog.open || e.altKey) return;
  if (
    (e.key === "/" && e.target !== $("#query")) ||
    ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k")
  ) {
    e.preventDefault();
    if (state.tab === 3) switchTab(0);
    $("#query").select();
    $("#query").focus();
  } else if (
    e.key === "r" &&
    !e.ctrlKey &&
    !e.metaKey &&
    !e.target.matches("input,select")
  )
    refresh();
};
document.onvisibilitychange = () => {
  if (!document.hidden && !paused && !dialog.open) refresh();
};
switchTab(0);
metrics();
status();
schedule();
refresh();
setInterval(() => {
  if (!closed && (paused || document.hidden || dialog.open))
    api("heartbeat").catch(() => {});
}, 60000);

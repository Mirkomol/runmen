"use strict";
const $ = (selector) => document.querySelector(selector);
const icon = (name) =>
  '<svg aria-hidden="true"><use href="/icons.svg#' + name + '"/></svg>';
const esc = (text) =>
  String(text)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
const token = location.hash.slice(1) || sessionStorage.getItem("runmen");
if (token) sessionStorage.setItem("runmen", token);
history.replaceState(null, "", "/");
const tabs = [
  ["Network", "Portlar"],
  ["Layers", "Jarayonlar"],
  ["History", "Portlar tarixi"],
];
let tab = 0,
  protocol = "Hammasi",
  paused = false,
  busy = false,
  closed = false,
  sort = "port",
  direction = 1;
let processes = [],
  ports = [],
  events = [],
  samples = [],
  updated;
const time = (date) => new Date(date).toLocaleTimeString("en-GB");
const mb = (kb) => (kb / 1024).toFixed(1) + " MB";
const host = (s) =>
  s.Address.includes(":") ? "[" + s.Address + "]" : s.Address;
const address = (s) => host(s) + ":" + s.Port;
const url = (s) =>
  ([443, 8443].includes(s.Port) ? "https" : "http") +
  "://" +
  (s.Address === "*"
    ? s.Family === "IPv6"
      ? "[::1]"
      : "127.0.0.1"
    : host(s)) +
  ":" +
  s.Port;
const button = (action, label, image, disabled = false) =>
  '<button data-action="' +
  action +
  '" title="' +
  label +
  '" aria-label="' +
  label +
  '" ' +
  (disabled ? "disabled" : "") +
  ">" +
  icon(image) +
  "</button>";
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
function indexPorts(list) {
  return new Map(
    list.map((row) => [
      JSON.stringify([row.p.PID, row.p.Start, row.p.Name, row.s]),
      row,
    ]),
  );
}
function ingest(data) {
  processes = data.Processes;
  const next = processes.flatMap((p) =>
    (p.Sockets || []).map((s) => ({ p, s })),
  );
  if (updated) {
    const before = indexPorts(ports),
      after = indexPorts(next);
    for (const [a, b, state] of [
      [before, after, "Yopildi"],
      [after, before, "Ochildi"],
    ]) {
      for (const [id, row] of a)
        if (!b.has(id)) events.unshift({ ...row, state, at: data.At });
    }
    events.length = Math.min(events.length, 500);
  }
  updated = data.At;
  ports = next;
  samples.push([
    new Set(ports.map((r) => r.s.Port)).size,
    new Set(ports.filter((r) => r.s.Local).map((r) => r.s.Port)).size,
    processes.length,
  ]);
  if (samples.length > 40) samples.shift();
}
function metrics() {
  $("#metrics").innerHTML = [
    ["Cable", "Band portlar", "Turli port raqamlari"],
    ["Radio", "Localhost", "Faqat loopback manzillar"],
    ["Layers", "Jarayonlar", "Mac’da ko‘rinadigan jami"],
  ]
    .map(([img, name, desc], i) => {
      const vals = samples.map((v) => v[i]);
      const lo = Math.min(...vals) - 1,
        hi = Math.max(...vals) + 1;
      const points = vals.map((v, k) => [
        (40 - vals.length + k) * 3 + 2,
        47 - ((v - lo) * 42) / (hi - lo),
      ]);
      const line = points.map((p) => p.join(",")).join(" ");
      const chart = vals.length
        ? '<svg class="chart" viewBox="0 0 122 54" aria-hidden="true"><defs><linearGradient id="g' +
          i +
          '" x2="0" y2="1"><stop stop-color="currentColor" stop-opacity=".24"/><stop offset="1" stop-color="currentColor" stop-opacity="0"/></linearGradient></defs><polygon fill="url(#g' +
          i +
          ')" points="' +
          points[0][0] +
          ",54 " +
          line +
          ' 119,54"/><polyline points="' +
          line +
          '"/><circle cx="119" cy="' +
          points.at(-1)[1] +
          '" r="2.7"/></svg>'
        : "";
      return (
        "<article><div><i>" +
        icon(img) +
        "</i>" +
        name +
        "</div><strong>" +
        (vals.at(-1) ?? "–") +
        "</strong><small>" +
        desc +
        "</small>" +
        chart +
        "</article>"
      );
    })
    .join("");
}
function processCell(p) {
  const folder = p.Directory?.split("/").pop();
  const detail = folder ? "<small>" + esc(folder) + "</small>" : "";
  const [image, color] = [
    /node|deno|bun/i,
    /python|ruby|java/i,
    /postgres|mysql|redis|mongo/i,
    /chrome|safari|firefox/i,
    /docker|container/i,
  ]
    .map((re, i) =>
      re.test(p.Name)
        ? [
            ["Box", "green"],
            ["CodeXml", "blue"],
            ["Database", "orange"],
            ["Globe", "blue"],
            ["Server", "blue"],
          ][i]
        : null,
    )
    .find(Boolean) || ["Terminal", "purple"];
  return (
    '<div class="process"><i class="' +
    color +
    '">' +
    icon(image) +
    '</i><b title="' +
    esc(p.Directory || p.Name) +
    '">' +
    esc(p.Name) +
    detail +
    "</b></div>"
  );
}
function render() {
  const q = $("#query").value.toLowerCase().trim(),
    scope = $("#scope").value;
  const source = [ports, processes.map((p) => ({ p })), events][tab];
  const rows = source.filter(({ p, s, state }) => {
    if (s && protocol !== "Hammasi" && s.Protocol !== protocol) return false;
    if (s && scope !== "all" && s.Local !== (scope === "local")) return false;
    return [
      p.Name,
      p.Directory,
      p.PID,
      state,
      ...(s ? [s] : p.Sockets || []).flatMap((x) => [
        address(x),
        x.Protocol,
        x.Local ? "localhost" : "",
        x.Family,
      ]),
    ]
      .join(" ")
      .toLowerCase()
      .includes(q);
  });
  const values = ({ p, s, at }) => ({
    name: p.Name,
    pid: p.PID,
    port: s?.Port,
    protocol: s?.Protocol,
    host: s?.Address,
    cpu: p.CPU,
    ram: p.KB,
    at,
  });
  rows.sort((a, b) => {
    const x = values(a)[sort],
      y = values(b)[sort];
    return direction * (typeof x === "string" ? x.localeCompare(y) : x - y);
  });
  const cols = [
    {
      port: "Port",
      name: "Jarayon",
      pid: "PID",
      host: "Manzil",
      protocol: "Protokol",
      "": "Amallar",
    },
    {
      name: "Jarayon",
      pid: "PID",
      cpu: "CPU",
      ram: "Xotira",
      ports: "Portlar",
      "": "Amallar",
    },
    {
      at: "Vaqt",
      port: "Port",
      name: "Jarayon",
      pid: "PID",
      host: "Manzil",
      protocol: "Protokol",
      state: "Holat",
    },
  ][tab];
  $("thead").innerHTML =
    "<tr>" +
    Object.entries(cols)
      .map(
        ([k, label]) =>
          "<th>" +
          (k && k !== "ports" && k !== "state"
            ? '<button data-sort="' +
              k +
              '">' +
              label +
              (k === sort
                ? icon(direction === 1 ? "ChevronUp" : "ChevronDown")
                : "") +
              "</button>"
            : label) +
          "</th>",
      )
      .join("") +
    "</tr>";
  $("tbody").innerHTML = rows
    .map(({ p, s, at, state }, i) => {
      const stop = button(
        "stop",
        p.CanStop ? "Jarayonni to‘xtatish" : "Himoyalangan jarayon",
        p.CanStop ? "Square" : "Lock",
        !p.CanStop,
      );
      const cells = {
        name: processCell(p),
        pid: "<code>" + p.PID + "</code>",
        cpu: p.CPU.toFixed(1) + "%",
        ram: mb(p.KB),
        ports:
          [...new Set((p.Sockets || []).map((x) => x.Port))].join(", ") || "—",
        at: time(at),
        state:
          '<span class="badge ' +
          (state === "Ochildi" ? "green" : "orange") +
          '">' +
          state +
          "</span>",
      };
      if (s) {
        cells.port = '<code class="port">:' + s.Port + "</code>";
        cells.host =
          "<code>" +
          esc(s.Address === "*" ? "* · " + s.Family : s.Address) +
          "</code>" +
          (s.Local ? "<small>localhost</small>" : "");
        cells.protocol =
          '<span class="badge ' +
          (s.Protocol === "TCP" ? "blue" : "purple") +
          '">' +
          s.Protocol +
          "</span>";
      }
      cells[""] =
        '<div class="actions">' +
        (s
          ? button("copy", "Manzilni nusxalash", "Copy") +
            (s.Protocol === "TCP"
              ? button("open", "Brauzerda ochish", "ArrowUpRight")
              : "")
          : "") +
        stop +
        "</div>";
      return (
        '<tr data-index="' +
        i +
        '">' +
        Object.keys(cols)
          .map((k) => "<td>" + cells[k] + "</td>")
          .join("") +
        "</tr>"
      );
    })
    .join("");
  $("tbody").onclick = async (e) => {
    const btn = e.target.closest("button");
    if (!btn) return;
    const { p, s } = rows[btn.closest("tr").dataset.index];
    if (btn.dataset.action === "stop" && p.CanStop) confirmStop(p);
    if (btn.dataset.action === "open")
      window.open(url(s), "_blank", "noopener,noreferrer");
    if (btn.dataset.action === "copy") {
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
  $("#count").textContent =
    rows.length +
    " / " +
    source.length +
    " ta " +
    ["soket", "jarayon", "hodisa"][tab];
  $("#note").textContent = [
    "TCP LISTEN va band UDP · * barcha interfeyslar",
    "CPU bir nechta yadroda 100% dan oshishi mumkin",
    "Shu sessiyadagi so‘nggi 500 hodisa",
  ][tab];
  $("#empty").hidden = !!rows.length;
  $("#empty").textContent = !updated
    ? "Ma’lumot kutilmoqda…"
    : source.length
      ? "Mos natija topilmadi"
      : tab === 2
        ? "Port ochilsa yoki yopilsa, shu yerda ko‘rinadi."
        : "Band port topilmadi";
}
function switchTab(n) {
  tab = n;
  sort = ["port", "ram", "at"][n];
  direction = n === 0 ? 1 : -1;
  $("nav").innerHTML = tabs
    .map(
      ([img, label], i) =>
        '<button data-tab="' +
        i +
        '" aria-pressed="' +
        (i === tab) +
        '">' +
        icon(img) +
        label +
        "</button>",
    )
    .join("");
  $("#title").textContent = tabs[n][1];
  $("#query").value = "";
  $(".filters").hidden = n === 1;
  render();
}
function filters() {
  $("#protocol").innerHTML = ["Hammasi", "TCP", "UDP"]
    .map(
      (p) =>
        '<button aria-pressed="' + (protocol === p) + '">' + p + "</button>",
    )
    .join("");
  render();
}
function status() {
  const failed = !$("#error").hidden;
  $("#live").className = paused || failed ? "idle" : "";
  $("#live").textContent = failed ? "Uzildi" : paused ? "Pauzada" : "Jonli";
  $("#stamp").textContent = updated
    ? "Oxirgi yangilanish · " +
      time(updated) +
      (paused ? "" : "   /   Har 5 soniyada")
    : "Ulanmoqda…";
  $("#pause").innerHTML = paused
    ? icon("Play") + "Davom etish"
    : icon("Pause") + "Pauza";
}
async function refresh() {
  if (busy || closed) return;
  busy = true;
  $("#refresh").classList.add("spin");
  try {
    ingest(await api("snapshot"));
    $("#error").hidden = true;
    metrics();
    render();
  } catch (e) {
    $("#error").hidden = false;
    $("#error").textContent =
      "Yangilanmadi. " +
      (e instanceof TypeError ? "Runmen’ni qayta oching." : e.message);
  } finally {
    busy = false;
    status();
    $("#refresh").classList.remove("spin");
  }
}
const dialog = $("dialog");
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
    "<p>Localhost faqat shu Mac’dan ochiladi. * barcha interfeyslarni bildiradi. Tashqaridan ulanish imkoniyati xavfsizlik devoriga ham bog‘liq.</p><p>↗ TCP manzilini HTTP orqali ochadi (443 va 8443 uchun HTTPS). Hamma portlarda veb-sahifa mavjud emas.</p><p>macOS ayrim soketlarni yashirishi mumkin. Qulf belgisi himoyalangan jarayonni bildiradi. SIGTERM so‘rovini dastur rad qilishi mumkin.</p><p>Ma’lumotlar Mac’da qoladi. Brauzer yopilgach, Runmen taxminan 10 daqiqada o‘chadi.</p>",
  );
$("#quit").onclick = () =>
  modal(
    "Runmen yopilsinmi?",
    "<p>Kuzatuv tugaydi va sessiya tarixi tozalanadi. Boshqa jarayonlar ishlashda davom etadi.</p>",
    "Chiqish",
    async () => {
      await api("quit", {});
      closed = true;
      document.body.innerHTML =
        '<main class="wrap"><h1>Runmen yopildi</h1>Bu oynani yopishingiz mumkin.</main>';
    },
  );
$("nav").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) switchTab(+b.dataset.tab);
};
$("thead").onclick = (e) => {
  const b = e.target.closest("button");
  if (b) {
    direction = sort === b.dataset.sort ? -direction : 1;
    sort = b.dataset.sort;
    render();
  }
};
$("#protocol").onclick = (e) => {
  if (e.target.matches("button")) {
    protocol = e.target.textContent;
    filters();
  }
};
$("#scope").onchange = render;
$("#query").oninput = render;
$("#refresh").onclick = refresh;
$("#pause").onclick = () => {
  paused = !paused;
  status();
  if (!paused) refresh();
};
document.onkeydown = (e) => {
  if (
    !closed &&
    !dialog.open &&
    e.key === "/" &&
    document.activeElement !== $("#query")
  ) {
    e.preventDefault();
    $("#query").focus();
  }
};
switchTab(0);
filters();
metrics();
status();
refresh();
setInterval(() => {
  if (!closed && !paused && !dialog.open) refresh();
}, 5000);
setInterval(() => {
  if (!closed && (paused || dialog.open)) api("heartbeat").catch(() => {});
}, 60000);

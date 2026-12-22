import { address, url, state, data, view, size } from "./model.js";
export const $ = (selector) => document.querySelector(selector);
export const icon = (name) =>
  '<svg aria-hidden="true"><use href="/icons.svg#' + name + '"/></svg>';
export const esc = (text) =>
  String(text)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
export const time = (date) => new Date(date).toLocaleTimeString("en-GB");
export const memory = (kb) =>
  kb >= 1048576
    ? (kb / 1048576).toFixed(2) + " GB"
    : (kb / 1024).toFixed(1) + " MB";
function button(action, label, image, disabled = false) {
  return `<button data-action="${action}" title="${label}" aria-label="${label}" ${disabled ? "disabled" : ""}>${icon(image)}</button>`;
}
const cards = () =>
  state.developer
    ? [
        ["Cable", "Band portlar"],
        ["Radio", "Localhost"],
        ["Layers", "Jarayonlar"],
      ]
    : [
        ["Globe", "Veb-portlar"],
        ["Layers", "Jarayonlar"],
        ["ShieldCheck", "HTTPS"],
      ];
const values = (i) =>
  data.samples.map((v) => (state.developer ? v.full : v.simple)[i]);
function ribbon(i) {
  const curves = [
    "M-5 81 C30 82 40 26 88 50 S136 90 210 11",
    "M-5 80 C53 94 50 10 113 48 S167 43 210 21",
    "M-5 89 C39 66 45 98 93 52 S157 52 210 33",
  ];
  return `<svg class="ribbon" viewBox="0 0 200 94" aria-hidden="true"><defs><linearGradient id="ink${i}" x2=".8" y2=".6"><stop stop-color="currentColor" stop-opacity="0"/><stop offset="1" stop-color="currentColor"/></linearGradient></defs>${Array.from({ length: 17 }, (_, k) => `<path d="${curves[i]}" transform="translate(0 ${k * 2.5}) rotate(${-k * 0.9} 100 65)" stroke="url(#ink${i})" opacity="${0.68 - k * 0.024}"/>`).join("")}</svg>`;
}
export function metrics() {
  if ($("#metrics").dataset.mode !== String(state.developer)) {
    $("#metrics").dataset.mode = String(state.developer);
    $("#metrics").innerHTML = cards()
      .map(
        ([img, title], i) =>
          `<button data-chart="${i}" title="O‘lchovlar tarixini ko‘rish"><span><i>${icon(img)}</i>${title}</span><strong></strong>${ribbon(i)}</button>`,
      )
      .join("");
  }
  document
    .querySelectorAll("#metrics strong")
    .forEach((el, i) => (el.textContent = values(i).at(-1) ?? "–"));
}
export function chart(i) {
  const v = values(i),
    title = cards()[i][1];
  if (v.length < 2)
    return [title, "<p>Grafik uchun kamida ikki o‘lchov kerak.</p>"];
  const max = Math.max(...v, 1),
    start = data.samples[0].at,
    end = data.samples.at(-1).at;
  const path = v
    .map((n, k) =>
      [
        6 + (338 * (data.samples[k].at - start)) / Math.max(end - start, 1),
        116 - (106 * n) / max,
      ].join(","),
    )
    .join(" ");
  return [
    title,
    `<p>${v.length} ta o‘lchov · Eng kam ${Math.min(...v)} · Eng ko‘p ${Math.max(...v)}</p><svg class="trend" viewBox="0 0 350 124"><polyline points="${path}"/></svg><div class="axis"><code>${time(start)}</code><code>${time(end)}</code></div>`,
  ];
}
const types = [
  [/node|deno|bun/i, "Box", "green"],
  [/python|ruby|java/i, "CodeXml", "blue"],
  [/postgres|mysql|redis|mongo/i, "Database", "orange"],
  [/chrome|safari|firefox/i, "Globe", "blue"],
  [/docker|container/i, "Server", "blue"],
];
function processCell(p) {
  const folder = p.Directory?.split("/").pop();
  const [, img, color] = types.find(([regex]) => regex.test(p.Name)) || [
    null,
    "Terminal",
    "purple",
  ];
  return `<button class="process" data-action="details" title="Jarayon tafsilotlari"><i class="${color}">${icon(img)}</i><b>${esc(p.Name)}${folder && folder !== p.Name ? "<small>" + esc(folder) + "</small>" : ""}</b></button>`;
}
const columns = [
  {
    port: "Port",
    name: "Jarayon",
    host: "Manzil",
    protocol: "Protokol",
    pid: "PID",
    actions: "Amallar",
  },
  {
    name: "Jarayon",
    pid: "PID",
    cpu: "CPU",
    ram: "Xotira",
    ports: "Portlar",
    actions: "Amallar",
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
];
function rowHTML({ p, s, at, state: event }, i) {
  const { developer, tab } = state;
  const cells = { name: processCell(p), pid: "<code>" + p.PID + "</code>" };
  if (s) {
    const proto = developer ? s.Protocol : s.Web.toUpperCase();
    const host = developer
      ? s.Address === "*"
        ? "* · " + s.Family
        : s.Address
      : url(s);
    cells.port = '<code class="port">:' + s.Port + "</code>";
    cells.host =
      "<code>" +
      esc(host) +
      "</code>" +
      (developer && s.Local ? "<small>localhost</small>" : "");
    cells.protocol = `<span class="badge ${["TCP", "HTTP"].includes(proto) ? "blue" : "purple"}">${proto}</span>`;
  } else {
    cells.cpu = p.CPU.toFixed(1) + "%";
    cells.ram = memory(p.KB);
    cells.ports =
      [...new Set((p.Sockets || []).map((x) => x.Port))].join(", ") || "—";
  }
  if (tab === 2) {
    cells.at = time(at);
    cells.state = `<span class="badge ${event === "Ochildi" ? "green" : "orange"}">${event}</span>`;
  } else {
    let actions = s ? button("copy", "Manzilni nusxalash", "Copy") : "";
    if (s?.Protocol === "TCP")
      actions += button("open", "Brauzerda ochish", "ArrowUpRight");
    actions += button(
      "stop",
      p.CanStop ? "Jarayonni to‘xtatish" : "Himoyalangan jarayon",
      p.CanStop ? "CircleStop" : "Lock",
      !p.CanStop,
    );
    cells.actions = '<div class="actions">' + actions + "</div>";
  }
  return `<tr data-index="${i}">${Object.keys(columns[tab])
    .map((k) => "<td>" + cells[k] + "</td>")
    .join("")}</tr>`;
}
let lastHead = "",
  lastBody = "";
export function render() {
  const { tab, sort, direction, page, developer } = state;
  const { total, rows } = view();
  const head =
    "<tr>" +
    Object.entries(columns[tab])
      .map(([k, label]) => {
        const selected = k === sort;
        if (["actions", "ports", "state"].includes(k))
          return "<th>" + label + "</th>";
        return `<th ${selected ? 'aria-sort="' + (direction === 1 ? "ascending" : "descending") + '"' : ""}><button data-sort="${k}">${label}${selected ? icon(direction === 1 ? "ChevronUp" : "ChevronDown") : ""}</button></th>`;
      })
      .join("") +
    "</tr>";
  if (lastHead !== head) {
    $("thead").innerHTML = head;
    lastHead = head;
  }
  const html = rows.map(rowHTML).join("");
  if (html !== lastBody) {
    $("tbody").innerHTML = html;
    lastBody = html;
  }
  $("#count").textContent = total;
  $("#pager").hidden = total <= size;
  $("#prev").disabled = !page;
  $("#next").disabled = (page + 1) * size >= total;
  $("#range").textContent =
    page * size + 1 + "–" + (page * size + rows.length) + " / " + total;
  $("#note").textContent = [
    developer
      ? "TCP LISTEN va UDP · * barcha interfeyslar"
      : "Jarayon nomini bosib tafsilotlarni ko‘ring",
    "CPU bir nechta yadroda 100% dan oshishi mumkin",
    "Sessiyadagi so‘nggi 500 hodisa",
  ][tab];
  $("#empty").hidden = !!total;
  if (!total) {
    const filtered =
      state.query || state.protocol !== "Hammasi" || state.scope !== "all";
    const copy = !data.updated
      ? ["Ma’lumot kutilmoqda", ""]
      : filtered
        ? ["Mos natija topilmadi", "Qidiruv yoki filtrlarni o‘zgartiring."]
        : tab === 2
          ? [
              "Tarix hozircha bo‘sh",
              "Port ochilsa yoki yopilsa, shu yerda ko‘rinadi.",
            ]
          : developer
            ? ["Natija yo‘q", "Yangilash tugmasini bosing."]
            : [
                "Veb-server topilmadi",
                "Loyihangizni ishga tushiring yoki Developer Mode’ni yoqing.",
              ];
    $("#empty").innerHTML =
      icon(filtered ? "SearchX" : tab === 2 ? "History" : "Server") +
      "<h2>" +
      copy[0] +
      "</h2>" +
      copy[1] +
      (filtered
        ? '<button class="btn" id="reset">Filtrlarni tozalash</button>'
        : "");
  }
  return rows;
}

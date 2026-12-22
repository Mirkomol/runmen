import { $, icon, time } from "./ui.js";

const series = [
  [
    "CPU",
    "Protsessor",
    "Cpu",
    "Barcha yadrolar bo‘yicha o‘rtacha yuk. 100% — barcha yadrolar band.",
  ],
  [
    "GPU",
    "Grafika",
    "CircuitBoard",
    "Grafik protsessorning bandlik darajasi. Bir nechta GPU bo‘lsa, eng bandi ko‘rsatiladi.",
  ],
  [
    "RAM",
    "Tezkor xotira",
    "HardDrive",
    "Band xotira ulushi. Yuqori foizning o‘zi xotira yetishmayotganini anglatmaydi.",
  ],
];
const history = [];
let minutes = 1;
export function lastSample() {
  return history.at(-1)?.At;
}
const gib = (v) => (v / 2 ** 30).toFixed(1) + " GB";
const value = (n) => (n == null ? "—" : Math.round(n) + "%");

function setup() {
  $("#resources").innerHTML =
    `<div class="period"><span>Mac bo‘yicha umumiy foydalanish</span><div id="window">${[1, 5, 15].map((m) => `<button data-minutes="${m}" aria-pressed="${minutes === m}">${m} daq</button>`).join("")}</div></div>
 ${series.map(([id, title, img, help]) => `<article class="gauge" id="g${id}"><div class="summary"><div class="chip"><i>${icon(img)}</i><div><b>${id}</b><small>${title}</small></div></div><strong>—</strong><div class="reading"></div></div><div class="plot"></div><p>${help}</p></article>`).join("")}
 <section class="self"><div class="chip"><img width="34" src="/logo.svg" alt=""><div><b>Runmen sarfi</b><small>Brauzer sarfi kiritilmagan</small></div></div><div>CPU <b id="selfCPU">—</b></div><div>RAM <b id="selfRAM">—</b></div></section>`;
  $("#window").onclick = (e) => {
    const target = e.target.closest("button");
    if (!target) return;
    minutes = Number(target.dataset.minutes);
    for (const b of $("#window").children)
      b.setAttribute("aria-pressed", b === target);
    draw();
  };
}

export function addSample(sample, interval) {
  if (lastSample() === sample.At) return;
  if (sample.At < lastSample()) history.length = 0;
  history.push({
    ...sample,
    interval,
    RAM: sample.Total ? (sample.Used / sample.Total) * 100 : null,
  });
  while (history.length > 901 || history[0].At < sample.At - 900000)
    history.shift();
  draw();
}
export function draw() {
  if (!$("#window")) setup();
  const now = history.at(-1);
  if (!now) {
    for (const el of document.querySelectorAll(".plot"))
      el.textContent = "O‘lchash uchun kuzatuvni davom ettiring.";
    return;
  }
  const from = now.At - minutes * 60000;
  const points = history.filter((s) => s.At >= from);
  for (const [key] of series) {
    const card = $("#g" + key);
    const n = now[key];
    card.querySelector("strong").textContent = value(n);
    card.querySelector(".reading").textContent =
      n == null
        ? ""
        : key === "RAM"
          ? gib(now.Used) + " / " + gib(now.Total)
          : n < 30
            ? "Yengil yuk"
            : n < 75
              ? "O‘rtacha yuk"
              : "Yuqori yuk";
    const graph = card.querySelector(".plot");
    if (n == null) {
      if (graph.querySelector(".unavailable")) continue;
      graph.innerHTML =
        '<div class="unavailable">' +
        (key === "GPU"
          ? "GPU ma’lumoti mavjud emas"
          : key === "CPU"
            ? now.AppCPU == null
              ? "Keyingi o‘lchov kutilmoqda…"
              : "CPU ma’lumoti mavjud emas"
            : "Xotira ma’lumoti mavjud emas") +
        "</div>";
      continue;
    }
    let lines = [],
      current = [];
    for (const [index, row] of points.entries()) {
      if (
        row[key] == null ||
        (index > 0 &&
          row.At - points[index - 1].At >
            Math.max(row.interval, points[index - 1].interval) * 1800 + 1000)
      ) {
        if (current.length) lines.push(current);
        current = [];
      }
      if (row[key] != null)
        current.push([
          6 + ((row.At - from) / (now.At - from)) * 588,
          104 - row[key],
        ]);
    }
    if (current.length) lines.push(current);
    graph.innerHTML = `<div class="graph"><svg viewBox="0 0 600 110" preserveAspectRatio="none" role="img" aria-label="${key}, oxirgi ${minutes} daqiqa, hozir ${value(n)}"><defs><linearGradient id="fill${key}" x2="0" y2="1"><stop stop-color="currentColor" stop-opacity=".30"/><stop offset="1" stop-color="currentColor" stop-opacity=".04"/></linearGradient></defs>
  <path d="M6 4H594 M6 54H594 M6 104H594" class="gridline"/>
  ${lines
    .map((line) => {
      const path = line.map((p) => p.join(",")).join(" ");
      return `<polygon points="${line[0][0]},104 ${path} ${line.at(-1)[0]},104" fill="url(#fill${key})" stroke="none"/><polyline points="${path}" vector-effect="non-scaling-stroke"/>`;
    })
    .join("")}
  <circle cx="594" cy="${104 - n}" r="3" fill="currentColor"/></svg>
  <div class="scale"><span>100%</span><span>50%</span><span>0%</span></div></div>
  <div class="timestamps"><span>${time(from)}</span><span>${time(now.At)}</span></div>`;
  }
  $("#selfCPU").textContent =
    now.AppCPU == null ? "—" : now.AppCPU.toFixed(2) + "%";
  $("#selfRAM").textContent = now.AppRAM
    ? (now.AppRAM / 2 ** 20).toFixed(1) + " MB"
    : "—";
}

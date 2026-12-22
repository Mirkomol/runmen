export const state = {
  tab: 0,
  developer: false,
  protocol: "Hammasi",
  sort: "port",
  direction: 1,
  page: 0,
  query: "",
  scope: "all",
};
export const data = {
  processes: [],
  ports: [],
  events: [],
  samples: [],
  updated: 0,
};
export const size = 50;
export const address = (s) =>
  (s.Address.includes(":") ? "[" + s.Address + "]" : s.Address) + ":" + s.Port;
export function url(s) {
  const scheme = s.Web || ([443, 8443].includes(s.Port) ? "https" : "http");
  const target = ["*", "0.0.0.0", "::"].includes(s.Address)
    ? (s.Family === "IPv6" ? "[::1]" : "127.0.0.1") + ":" + s.Port
    : address(s);
  return scheme + "://" + target;
}
function index(rows) {
  return new Map(
    rows.map((r) => [
      JSON.stringify([
        r.p.PID,
        r.p.Start,
        r.p.Name,
        r.s.Address,
        r.s.Family,
        r.s.Port,
        r.s.Protocol,
      ]),
      r,
    ]),
  );
}
function distinct(rows, key) {
  return new Set(rows.map(key)).size;
}
export function ingest({ Processes, At }) {
  if (At === data.updated) return;
  const ports = Processes.flatMap((p) =>
    (p.Sockets || []).map((s) => ({ p, s })),
  );
  if (data.updated) {
    const old = index(data.ports),
      next = index(ports),
      changes = [];
    for (const [a, b, state] of [
      [old, next, "Yopildi"],
      [next, old, "Ochildi"],
    ]) {
      for (const [key, row] of a)
        if (!b.has(key)) changes.push({ ...row, state, at: At });
    }
    data.events = changes.concat(data.events).slice(0, 500);
  }
  data.ports = ports;
  data.processes = Processes.map((p) => ({ p }));
  data.updated = At;
  const web = ports.filter((r) => r.s.Web);
  const count = (list) => distinct(list, (r) => r.s.Port);
  data.samples.push({
    at: At,
    simple: [
      count(web),
      distinct(web, (r) => r.p.PID),
      count(web.filter((r) => r.s.Web === "https")),
    ],
    full: [
      count(ports),
      count(ports.filter((r) => r.s.Local)),
      Processes.length,
    ],
  });
  if (data.samples.length > 40) data.samples.shift();
}
export function view() {
  const { tab, developer, protocol, query, scope, sort, direction } = state;
  const source = [data.ports, data.processes, data.events][tab];
  const rows = source.filter(({ s, p, state: event }) => {
    if (!developer && !s?.Web) return false;
    if (
      s &&
      protocol !== "Hammasi" &&
      (developer ? s.Protocol : s.Web.toUpperCase()) !== protocol
    )
      return false;
    if (s && scope !== "all" && s.Local !== (scope === "local")) return false;
    if (!query) return true;
    return [
      p.Name,
      p.Directory,
      p.PID,
      event,
      ...(s ? [s] : p.Sockets || []).flatMap((x) => [
        address(x),
        x.Web ? url(x) : "",
        x.Web || x.Local ? "localhost:" + x.Port : "",
        x.Family,
        x.Protocol,
      ]),
    ]
      .join(" ")
      .toLowerCase()
      .includes(query);
  });
  const select = {
    name: (r) => r.p.Name,
    pid: (r) => r.p.PID,
    ram: (r) => r.p.KB,
    cpu: (r) => r.p.CPU,
    at: (r) => r.at,
    host: (r) => (developer ? r.s.Address : url(r.s)),
    port: (r) => r.s.Port,
    protocol: (r) => (developer ? r.s.Protocol : r.s.Web),
  }[sort];
  rows.sort((a, b) => {
    const x = select(a),
      y = select(b);
    return direction * (typeof x === "string" ? x.localeCompare(y) : x - y);
  });
  state.page = Math.min(
    state.page,
    Math.max(0, Math.ceil(rows.length / size) - 1),
  );
  return {
    total: rows.length,
    rows: rows.slice(state.page * size, (state.page + 1) * size),
  };
}

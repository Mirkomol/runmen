import test from "node:test";
import assert from "node:assert/strict";
import { state, data, view, ingest, url, size } from "../web/model.js";

const socket = (Port, Web) => ({
  Port,
  Web,
  Protocol: "TCP",
  Address: "127.0.0.1",
  Local: true,
});
const Processes = Array.from({ length: 132 }, (_, i) => ({
  PID: 1000 + i,
  Start: "start",
  Name: i ? "worker" : "node",
  Directory: i ? "" : "/local/atlas",
  KB: i,
  CPU: i,
  Sockets:
    i === 0
      ? [socket(3000, "http"), socket(8443, "https")]
      : i === 1
        ? [socket(1234, "")]
        : null,
}));
test("web mode, search, protocol filter and address formatting", () => {
  ingest({ Processes, At: 1000 });
  assert.equal(view().total, 2);
  state.query = "localhost:3000";
  assert.equal(view().rows[0].p.Name, "node");
  state.query = "atlas";
  state.protocol = "HTTPS";
  assert.equal(view().rows[0].s.Port, 8443);
  assert.equal(
    url({ ...socket(8443, "https"), Address: "*", Family: "IPv6" }),
    "https://[::1]:8443",
  );
});
test("developer mode paginates and clamps the page after filtering", () => {
  Object.assign(state, {
    developer: true,
    tab: 1,
    sort: "ram",
    direction: -1,
    page: 0,
    query: "",
    protocol: "Hammasi",
  });
  assert.equal(view().rows.length, size);
  assert.equal(view().rows[0].p.KB, 131);
  state.page = 2;
  assert.equal(view().rows.length, 32);
  state.query = "atlas";
  assert.equal(view().total, 1);
  assert.equal(state.page, 0);
});
test("history only records transitions and limits retained data", () => {
  for (let i = 1; i < 205; i++)
    ingest({ Processes: i % 2 ? [] : Processes, At: 1000 + i });
  assert.equal(data.samples.length, 40);
  assert.equal(data.events.length, 500);
  assert.equal(data.events[0].state, "Ochildi");
  Object.assign(state, { developer: false, tab: 2, query: "", sort: "at" });
  assert.ok(view().rows.every((r) => r.s.Web));
});

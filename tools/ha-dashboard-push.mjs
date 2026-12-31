#!/usr/bin/env node
import { readFileSync } from "node:fs";
import { basename } from "node:path";

const [file, urlPath = basename(file ?? "", ".json")] = process.argv.slice(2);
const { HA_URL = "http://raspberrypi-5:8123", HA_TOKEN } = process.env;
if (!file || !HA_TOKEN) {
  console.error("usage: HA_TOKEN=... [HA_URL=...] tools/ha-dashboard-push.mjs <dashboard.json> [url_path]");
  process.exit(2);
}

const config = JSON.parse(readFileSync(file, "utf8"));
const ws = new WebSocket(`${HA_URL.replace(/^http/, "ws")}/api/websocket`);
let nextId = 1;
const pending = new Map();

const call = (msg) =>
  new Promise((resolve, reject) => {
    const id = nextId++;
    pending.set(id, { resolve, reject });
    ws.send(JSON.stringify({ id, ...msg }));
  });

ws.onerror = () => {
  console.error(`cannot connect to ${HA_URL}`);
  process.exit(1);
};

ws.onmessage = async ({ data }) => {
  const msg = JSON.parse(data);
  if (msg.type === "auth_required") return ws.send(JSON.stringify({ type: "auth", access_token: HA_TOKEN }));
  if (msg.type === "auth_invalid") throw new Error(`auth: ${msg.message}`);
  if (msg.type === "auth_ok") return run().catch((e) => { console.error(e.message); process.exit(1); });
  const p = pending.get(msg.id);
  if (!p) return;
  pending.delete(msg.id);
  msg.success ? p.resolve(msg.result) : p.reject(new Error(`${msg.error.code}: ${msg.error.message}`));
};

async function run() {
  const dashboards = await call({ type: "lovelace/dashboards/list" });
  if (!dashboards.some((d) => d.url_path === urlPath)) {
    await call({
      type: "lovelace/dashboards/create",
      url_path: urlPath,
      title: config.title ?? urlPath,
      icon: "mdi:book-open-blank-variant",
      mode: "storage",
      show_in_sidebar: false,
      require_admin: false,
    });
    console.log(`created dashboard /${urlPath}`);
  }
  await call({ type: "lovelace/config/save", url_path: urlPath, config });
  console.log(`saved ${file} to /${urlPath}`);
  ws.close();
}

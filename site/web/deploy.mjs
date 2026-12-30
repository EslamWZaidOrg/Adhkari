// node deploy.mjs : puts dist/ on Cloudflare Pages. Needs CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID.
import { readFile, readdir } from "node:fs/promises";
const { project } = JSON.parse(await readFile(new URL("config.json", import.meta.url), "utf8")), dist = new URL("dist/", import.meta.url), form = new FormData();
form.set("metadata", JSON.stringify({ main_module: "worker.js", compatibility_date: "2026-12-01", bindings: [] }));
for (const f of await readdir(dist)) form.set(f, new File([await readFile(new URL(f, dist))], f, { type: f.endsWith(".js") ? "application/javascript+module" : "application/octet-stream" }));
const packed = new Response(form), body = new FormData(); body.set("manifest", "{}"); body.set("branch", "main");
body.set("_worker.bundle", new File([await packed.arrayBuffer()], "_worker.bundle", { type: packed.headers.get("content-type") }));
const r = await (await fetch(`https://api.cloudflare.com/client/v4/accounts/${process.env.CLOUDFLARE_ACCOUNT_ID}/pages/projects/${project}/deployments`, { method: "POST", headers: { authorization: `Bearer ${process.env.CLOUDFLARE_API_TOKEN}` }, body })).json();
console.log(r.success ? `published: ${r.result.url}` : JSON.stringify(r.errors)); process.exit(r.success ? 0 : 1);

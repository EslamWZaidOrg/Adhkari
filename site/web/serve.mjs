// node serve.mjs : dist/ on http://localhost:8788, as it will run on Cloudflare.
import { registerHooks } from "node:module"; import { readFileSync } from "node:fs"; import { createServer } from "node:http"; import { fileURLToPath } from "node:url";
registerHooks({ load: (url, ctx, next) => (url.endsWith(".bin") ? { format: "module", shortCircuit: true, source: `export default Uint8Array.from(atob("${readFileSync(fileURLToPath(url)).toString("base64")}"), (c) => c.charCodeAt(0));` } : next(url, ctx)) });
const { default: worker } = await import("./dist/worker.js"), port = Number(process.env.PORT ?? 8788);
createServer(async (req, res) => { const r = await worker.fetch(new Request(`http://localhost:${port}${req.url}`, { method: req.method })); res.writeHead(r.status, Object.fromEntries([...r.headers].filter(([k]) => k !== "strict-transport-security"))); res.end(Buffer.from(await r.arrayBuffer())); }).listen(port, () => console.log(`http://localhost:${port}`));

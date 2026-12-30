import files from "virtual:files";
import build from "virtual:build";
import { llms, notFound, paths, render, robots, sitemap } from "./pages.mjs";
import { iso, today } from "./times.mjs";

const APK = "https://ahmedsaeedzahran2515.github.io/Adhkari/Adhkari.apk", TYPES = { js: "text/javascript; charset=utf-8", css: "text/css; charset=utf-8", svg: "image/svg+xml", png: "image/png", webp: "image/webp", woff2: "font/woff2", txt: "text/plain; charset=utf-8", webmanifest: "application/manifest+json" };
const SAFE = { "x-content-type-options": "nosniff", "referrer-policy": "strict-origin-when-cross-origin", "strict-transport-security": "max-age=31536000" };
const CSP = "default-src 'none'; img-src 'self'; style-src 'self'; script-src 'self'; font-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";
let version = { value: build.version, until: 0 }, pages = new Map(), pagesOf = "";

/** The version of the file that the button gives, from the page that carries it. */
async function current() {
  if (Date.now() < version.until) return version.value;
  version.until = Date.now() + 300_000;
  try {
    const r = await fetch(APK.replace("Adhkari.apk", "app.js"), { cf: { cacheTtl: 300, cacheEverything: true }, signal: AbortSignal.timeout(2500) });
    const found = r.ok && /^const VERSION = '(\d+(?:\.\d+){1,3})';/m.exec(await r.text());
    if (found) version.value = found[1];
  } catch { /* the one known when this was published */ }
  return version.value;
}

export default { async fetch(req) {
  const url = new URL(req.url), path = url.pathname, head = req.method === "HEAD";
  if (req.method !== "GET" && !head) return new Response(null, { status: 405, headers: { allow: "GET, HEAD" } });
  const send = (body, type, cache, status = 200) => new Response(head ? null : body, { status, headers: { ...SAFE, "content-type": type, "cache-control": cache, ...(type.startsWith("text/html") && { "content-security-policy": CSP }), ...(url.origin !== build.origin && { "x-robots-tag": "noindex" }) } });
  const go = (to, status = 301) => new Response(null, { status, headers: { location: to, ...SAFE } });

  if (path === "/Adhkari.apk") return go(APK + url.search, 302); // 72 MB, more than Pages accepts
  if (path === "/robots.txt") return send(robots(build.origin), "text/plain; charset=utf-8", "public, max-age=3600");
  if (path === "/sitemap.xml") return send(sitemap(build.origin, build.date), "application/xml; charset=utf-8", "public, max-age=3600");
  if (path === "/llms.txt") return send(llms(build.origin, await current()), "text/plain; charset=utf-8", "public, max-age=3600");
  if (build.indexNow && path === `/${build.indexNow}.txt`) return send(build.indexNow, "text/plain; charset=utf-8", "public, max-age=3600");
  if (build.googleFile && path === `/${build.googleFile}`) return send(`google-site-verification: ${build.googleFile}`, "text/html; charset=utf-8", "public, max-age=3600");
  if (Object.hasOwn(files, path)) { const ext = path.split(".").pop(); return send(files[path], TYPES[ext] ?? "application/octet-stream", url.searchParams.get("h") === build.hash || ext === "woff2" ? "public, max-age=31536000, immutable" : "public, max-age=86400"); }

  const clean = path.replace(/\/index\.html$/, "/").replace(/\/+/g, "/");
  const slashed = clean.endsWith("/") ? clean : `${clean}/`;
  if (paths.includes(slashed) && slashed !== path) return go(slashed + url.search);
  const ctx = { ...build, version: await current() };
  if (!paths.includes(path)) return send(notFound(ctx), "text/html; charset=utf-8", "public, max-age=60", 404);
  const key = `${iso(today())} ${ctx.version}`;
  if (key !== pagesOf) { pages = new Map(); pagesOf = key; }
  if (!pages.has(path)) pages.set(path, render(ctx, path));
  return send(pages.get(path), "text/html; charset=utf-8", "public, max-age=300");
} };

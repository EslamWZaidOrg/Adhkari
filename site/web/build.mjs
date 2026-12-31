// node build.mjs : bundles the web site into dist/ as one worker and the files it carries.
import { build } from "esbuild"; import { createHash } from "node:crypto"; import { fileURLToPath } from "node:url"; import { mkdir, readFile, readdir, rm, writeFile } from "node:fs/promises";
const here = new URL("./", import.meta.url), site = new URL("../", here), read = (u, base = here) => readFile(new URL(u, base), "utf8");
const config = JSON.parse(await read("config.json")), ORIGIN = config.origin;
const swap = (text, from, to) => { if (text.split(from).length !== 2) throw new Error(`site/ changed, look at: ${String(from).slice(0, 60)}`); return text.replace(from, () => to); };

// The page of the app stays the source of its own words, in both languages.
const html = await read("index.html", site); let app = await read("app.js", site);
const english = new Function(`${/const english = \{[\s\S]*?\n\};/.exec(app)[0]} return english;`)();
const symbols = Object.fromEntries([...html.matchAll(/<symbol id="i-([a-z]+)"[\s\S]*?<\/symbol>/g)].map((m) => [m[1], m[0]]));
symbols.moon = '<symbol id="i-moon" viewBox="0 0 256 256"><path d="M233.54,142.23a8,8,0,0,0-8-2,88.08,88.08,0,0,1-109.8-109.8,8,8,0,0,0-10-10,104.84,104.84,0,0,0-52.91,37A104,104,0,0,0,136,224a103.09,103.09,0,0,0,62.52-20.88,104.84,104.84,0,0,0,37-52.91A8,8,0,0,0,233.54,142.23ZM188.9,190.34A88,88,0,0,1,65.66,67.11a89,89,0,0,1,31.4-26A106,106,0,0,0,96,56,104.11,104.11,0,0,0,200,160a106,106,0,0,0,14.92-1.06A89,89,0,0,1,188.9,190.34Z"/></symbol>';
symbols.sun = '<symbol id="i-sun" viewBox="0 0 256 256"><path d="M120,40V16a8,8,0,0,1,16,0V40a8,8,0,0,1-16,0Zm72,88a64,64,0,1,1-64-64A64.07,64.07,0,0,1,192,128Zm-16,0a48,48,0,1,0-48,48A48.05,48.05,0,0,0,176,128ZM58.34,69.66A8,8,0,0,0,69.66,58.34l-16-16A8,8,0,0,0,42.34,53.66Zm0,116.68-16,16a8,8,0,0,0,11.32,11.32l16-16a8,8,0,0,0-11.32-11.32ZM192,72a8,8,0,0,0,5.66-2.34l16-16a8,8,0,0,0-11.32-11.32l-16,16A8,8,0,0,0,192,72Zm5.66,114.34a8,8,0,0,0-11.32,11.32l16,16a8,8,0,0,0,11.32-11.32ZM48,128a8,8,0,0,0-8-8H16a8,8,0,0,0,0,16H40A8,8,0,0,0,48,128Zm80,80a8,8,0,0,0-8,8v24a8,8,0,0,0,16,0V216A8,8,0,0,0,128,208Zm112-88H216a8,8,0,0,0,0,16h24a8,8,0,0,0,0-16Z"/></symbol>';
let main = /<main id="main">([\s\S]*?)<\/main>/.exec(html)[1].replace(/(src|href)="assets\//g, '$1="/assets/').replaceAll('href="Adhkari.apk" download', 'href="/Adhkari.apk" download rel="nofollow"');
main = main.replaceAll(/<h3 data-t="(s\d|f\d)t"/g, '<h3 data-t="$1t"');
main = swap(main, '<section class="send"', '<!--more-->\n\n  <section class="send"').replace('alt="" width="540" height="960"', 'alt="" width="540" height="960" fetchpriority="low"');
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
const en = main.replace(/(<(\w+)[^>]*\sdata-t="(\w+)"[^>]*>)[^<]*(<\/\2>)/g, (all, open, _, key, close) => { if (!english[key]) throw new Error(`no English for ${key}`); return open + esc(english[key]) + close; })
  .replace(/alt="[^"]*" data-t-alt="(\w+)"/g, (_, k) => `alt="${english[k]}" data-t-alt="${k}"`).replace(/aria-label="[^"]*" data-t-label="(\w+)"/g, (_, k) => `aria-label="${english[k]}" data-t-label="${k}"`).replaceAll("تحميل الآن", english.trial);
if (/[\u0600-\u06ff]/.test(en)) throw new Error(`Arabic left in the English page: ${/.{20}[\u0600-\u06ff]+.{20}/.exec(en)}`);

app = swap(app, "let language = 'ar';", "const language = document.documentElement.lang;");
app = swap(app, /const VERSION = '[^']*';/, "const VERSION = document.documentElement.dataset.version;");
app = swap(app, "const TRIAL_URL = 'Adhkari.apk';", "const TRIAL_URL = '/Adhkari.apk';");
app = swap(app, "TRIAL_URL.replace('.apk',", "'Adhkari.apk'.replace('.apk',");
app = swap(app, "button.href = `${TRIAL_URL}?v=${VERSION}`;", "button.href = `${TRIAL_URL}?v=${VERSION}`;\n    button.rel = 'nofollow';");
app = swap(app, /\$\('#language'\)\.addEventListener\([\s\S]*?\n\}\);/, "// A wird in the address goes along to the page in the other language.\n$('#language').addEventListener('click', (event) => { event.currentTarget.hash = location.hash; });");

const privacy = (await read("../assets/legal/privacy_ar.txt", site)).replace(/\r\n/g, "\n").trim().split(/\n\n+/).slice(1).map((b) => { const lines = b.split("\n"), li = lines.filter((l) => l.startsWith("- ")); return li.length ? `<h2>${esc(lines[0].replace(/:$/, ""))}</h2><ul>${li.map((l) => `<li>${esc(l.slice(2))}</li>`).join("")}</ul>` : `<p>${esc(b)}</p>`; }).join("");
// An empty page would be built without a word, and the store asks for this one.
if (!privacy.includes("<ul>")) throw new Error("the privacy text was not read");
// Light is the look of the site for everyone; dark is only for who asks for it with the button.
const css = (await read("style.css", site)).replace(/@media \(prefers-color-scheme: dark\) \{\s*:root \{([\s\S]*?)\}\s*\}/, (_, tokens) => `:root { color-scheme: light; }\n:root[data-theme="dark"] {\n    color-scheme: dark;${tokens}}`).replaceAll(/assets\/(IBMPlexSansArabic-\w+)\.ttf"\) format\("truetype"\)/g, '/assets/$1.woff2") format("woff2")') + await read("extra.css");
if (css.includes("prefers-color-scheme") || !css.includes('[data-theme="dark"]')) throw new Error("the dark colors moved in site/style.css");
const manifest = JSON.stringify({ name: "تطبيق أذكاري", short_name: "أذكاري", lang: "ar", dir: "rtl", start_url: "/", display: "browser", background_color: "#F7F3EB", theme_color: "#F7F3EB", icons: [{ src: "/assets/icon-192.png", sizes: "192x192", type: "image/png" }, { src: "/assets/icon-512.png", sizes: "512x512", type: "image/png" }] });

const out = { "/style.css": css, "/app.js": app, "/site.webmanifest": manifest };
for (const f of ["theme.js", "times.js", "tasbih.js", "hijri.js"]) out[`/${f}`] = await read(f);
for (const f of ["preview.png", "preview-book.png"]) out[`/${f}`] = await readFile(new URL(f, site)).catch(() => readFile(new URL(`assets/${f}`, site)));
for (const f of await readdir(new URL("assets/", site))) if (!f.endsWith(".ttf")) out[`/assets/${f}`] = await readFile(new URL(`assets/${f}`, site));
for (const f of await readdir(new URL("static/", here))) out[`/assets/${f}`] = await readFile(new URL(`static/${f}`, here));
const hash = createHash("sha256").update(css + app + Object.keys(out).filter((k) => k.endsWith(".js")).map((k) => out[k]).join("")).digest("hex").slice(0, 10);
const info = { origin: ORIGIN, date: new Date().toISOString().slice(0, 10), hash, version: /^version: *([0-9.]+)/m.exec(await read("../pubspec.yaml", site))[1], symbols, home: { ar: main, en }, privacy, verify: { google: config.googleVerify, bing: config.bingVerify }, googleFile: config.googleFile, indexNow: config.indexNow };

const dist = new URL("dist/", here); await rm(dist, { recursive: true, force: true }); await mkdir(dist);
const names = Object.keys(out); for (const [i, n] of names.entries()) await writeFile(new URL(`f${i}.bin`, dist), out[n]);
await build({ entryPoints: [fileURLToPath(new URL("worker.mjs", here))], outfile: fileURLToPath(new URL("worker.js", dist)), bundle: true, format: "esm", target: "es2022", minify: true, legalComments: "eof", external: ["./*.bin"], charset: "utf8",
  plugins: [{ name: "virtual", setup(b) {
    b.onResolve({ filter: /^virtual:/ }, (a) => ({ path: a.path, namespace: "v" })); b.onResolve({ filter: /\.bin$/ }, (a) => ({ path: a.path, external: true }));
    b.onLoad({ filter: /files/, namespace: "v" }, () => ({ contents: `${names.map((_, i) => `import f${i} from "./f${i}.bin";`).join("\n")}\nexport default { ${names.map((n, i) => `${JSON.stringify(n)}: f${i}`).join(", ")} };` }));
    b.onLoad({ filter: /build/, namespace: "v" }, () => ({ contents: `export default ${JSON.stringify(info)};` }));
  } }] });
console.log(`built ${names.length} files, version ${info.version}, for ${ORIGIN}`);

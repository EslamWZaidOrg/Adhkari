// node check.mjs [address] : reads every page as a search engine does, and says what is wrong.
const base = process.argv[2] ?? "http://localhost:8788", bad = [], say = (p, m) => bad.push(`${p}: ${m}`), get = (p, o) => fetch(base + p, { redirect: "manual", ...o });
const map = await (await get("/sitemap.xml")).text(), locs = [...map.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]), origin = new URL(locs[0]).origin, paths = locs.map((l) => l.slice(origin.length));
const robots = await (await get("/robots.txt")).text(); if (!robots.includes(`Sitemap: ${origin}/sitemap.xml`) || /Disallow: \//.test(robots)) say("/robots.txt", "wrong");
const seen = { title: new Map(), description: new Map(), h1: new Map() }, links = new Map(), attr = (h, re) => re.exec(h)?.[1]?.replace(/&quot;/g, '"').replace(/&amp;/g, "&");
for (const p of paths) {
  const r = await get(p), h = await r.text(); if (r.status !== 200) { say(p, `status ${r.status}`); continue; }
  const title = attr(h, /<title>([^<]*)/), description = attr(h, /<meta name="description" content="([^"]*)/), h1 = [...h.matchAll(/<h1[^>]*>([\s\S]*?)<\/h1>/g)];
  if (title.length < 20 || title.length > 70) say(p, `title ${title.length}: ${title}`); if (description.length < 70 || description.length > 175) say(p, `description ${description.length}: ${description}`);
  if (h1.length !== 1) say(p, `${h1.length} h1`);
  for (const [k, v] of [["title", title], ["description", description], ["h1", h1[0]?.[1]]]) { if (seen[k].has(v)) say(p, `same ${k} as ${seen[k].get(v)}`); seen[k].set(v, p); }
  if (attr(h, /<link rel="canonical" href="([^"]*)/) !== origin + p) say(p, "canonical"); if (/<meta name="robots" content="[^"]*noindex/.test(h)) say(p, "noindex");
  const data = JSON.parse(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(h)[1]);
  for (const f of data["@graph"].filter((x) => x["@type"] === "FAQPage")) { const text = h.replace(/<script[\s\S]*?<\/script>/g, "").replace(/<[^>]+>/g, "").replace(/\s+/g, " "); for (const q of f.mainEntity) for (const t of [q.name, q.acceptedAnswer.text]) if (!text.includes(t.replace(/&/g, "&amp;"))) say(p, `in the data but not on the page: ${t.slice(0, 50)}`); }
  if (/aggregateRating|reviewCount/.test(h)) say(p, "ratings"); if (/undefined|NaN|\[object/.test(h)) say(p, "a hole in the words");
  if (/(?:[\u0621-\u064A][\u064B-\u0652]+){3}/.test(h.replace(/<script[\s\S]*?<\/script>/g, ""))) say(p, "vowelled text: is it religious?");
  for (const m of h.matchAll(/<img (?![^>]*\balt=)[^>]*>/g)) say(p, `no alt: ${m[0]}`);
  for (const m of h.matchAll(/(?:href|src)="(\/[^"#]*)/g)) { if (!links.has(m[1])) links.set(m[1], p); }
  for (const u of data["@graph"].flatMap((x) => [x.image, x.screenshot, ...(x.itemListElement ?? []).map((i) => i.item)].flat()).filter(Boolean)) links.set(u.slice(origin.length), p);
}
for (const [l, from] of links) { const r = await get(l, { method: "HEAD" }); if (r.status !== 200 && !l.startsWith("/Adhkari.apk")) say(from, `${l} gives ${r.status}`); }
for (const p of paths) if (p !== "/" && !links.has(p)) say(p, "no page links to it");
const gone = await get("/no-such-page/"); if (gone.status !== 404 || !(await gone.text()).includes("noindex")) say("404", "wrong");
for (const [from, to] of [["/prayer-times/cairo", "/prayer-times/cairo/"], ["/index.html", "/"], ["/faq", "/faq/"]]) { const r = await get(from); if (r.status !== 301 || r.headers.get("location") !== to) say(from, `${r.status} ${r.headers.get("location")}`); }
const llms = await (await get("/llms.txt")).text(); for (const m of llms.matchAll(/\]\(([^)]+)\)/g)) if (!paths.includes(m[1].slice(origin.length))) say("/llms.txt", m[1]);
console.log(bad.length ? bad.join("\n") : `all good: ${paths.length} pages, ${links.size} links`); process.exit(bad.length ? 1 : 0);

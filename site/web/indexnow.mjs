// node indexnow.mjs : tells Bing, Yandex and the others of IndexNow which pages are new. Google does not take part.
import { readFile } from "node:fs/promises";
const { origin, indexNow: key } = JSON.parse(await readFile(new URL("config.json", import.meta.url), "utf8")), map = await (await fetch(`${origin}/sitemap.xml`)).text();
const urlList = [...map.matchAll(/<loc>([^<]+)/g)].map((m) => m[1]), r = await fetch("https://api.indexnow.org/indexnow", { method: "POST", headers: { "content-type": "application/json; charset=utf-8" }, body: JSON.stringify({ host: new URL(origin).host, key, keyLocation: `${origin}/${key}.txt`, urlList }) });
console.log(r.status, `${urlList.length} pages`, await r.text()); process.exit(r.ok ? 0 : 1);

// node --test : the web page must give the same minutes as the app, against the reference the app itself is tested with.
import assert from "node:assert/strict"; import { readFile } from "node:fs/promises"; import test from "node:test";
import { clock, hijri, places, qibla, timesOn, today } from "./times.mjs";
test("the 27 capitals agree within a minute all year", async () => {
  const rows = [...(await readFile(new URL("../../test/core/egypt_reference.dart", import.meta.url), "utf8")).matchAll(/^([^|\n]+)\|(\d{4})-(\d\d)-(\d\d)\|([\d|]+)$/gm)], by = new Map(places.map((p) => [p.key, p]));
  assert.equal(places.length, 27); assert.equal(rows.length, 27 * 28);
  for (const [line, key, y, m, d, cells] of rows) { const t = Object.values(timesOn(by.get(key), { y: +y, m: +m, d: +d })); cells.split("|").forEach((c, i) => assert.ok(Math.abs(t[i] - Date.UTC(+y, m - 1, +d, +c.slice(0, 2), +c.slice(2, 4), +c.slice(4))) <= 60_000, `${line} ${i}`)); }
});
test("Egypt's clock change and midnight", () => {
  const cairo = places[0], h = (m, d) => clock(timesOn(cairo, { y: 2026, m, d }).dhuhr).hm;
  assert.equal(h(4, 23), "11:54"); assert.equal(h(4, 24), "12:54"); assert.equal(h(10, 29), "12:40"); assert.equal(h(10, 30), "11:40");
  assert.deepEqual(today(new Date("2026-12-30T22:30:00Z")), { y: 2026, m: 12, d: 31 });
});
test("the app's own screenshot: 19 March 2026 in Cairo", () => {
  const t = timesOn(places[0], { y: 2026, m: 3, d: 19 }); assert.deepEqual(["fajr", "sunrise", "dhuhr", "asr"].map((k) => clock(t[k]).text), ["4:34", "6:00", "12:04", "3:30"]);
  assert.equal(hijri({ y: 2026, m: 3, d: 19 }).text, "30 رمضان 1447 هـ");
});
test("the qibla from Cairo", () => { const q = qibla(places[0]); assert.ok(q.bearing === 136, String(q.bearing)); });

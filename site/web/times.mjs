// Prayer times, the qibla and the Hijri date, worked out as the app does it (lib/core/prayer_times.dart, lib/core/qibla.dart).
import { CalculationMethod, Coordinates, PrayerTimes } from "adhan";
import places from "./places.json" with { type: "json" };
export { places };
export const PRAYERS = [["fajr", "الفجر"], ["sunrise", "الشروق"], ["dhuhr", "الظهر"], ["asr", "العصر"], ["maghrib", "المغرب"], ["isha", "العشاء"]];
const TZ = "Africa/Cairo";
const partsOf = new Intl.DateTimeFormat("en-US", { timeZone: TZ, year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "numeric", hourCycle: "h23" });
const cairo = (at) => Object.fromEntries(partsOf.formatToParts(at).map((p) => [p.type, Number(p.value)]));
/** The calendar day in Egypt, whatever the clock of the server says. */
export const today = (now = new Date()) => { const p = cairo(now); return { y: p.year, m: p.month, d: p.day }; };
export const addDays = ({ y, m, d }, n) => { const t = new Date(Date.UTC(y, m - 1, d + n)); return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate() }; };
export const iso = ({ y, m, d }) => `${y}-${String(m).padStart(2, "0")}-${String(d).padStart(2, "0")}`;
export function timesOn(place, { y, m, d }) {
  // the library reads the day from the local fields, so noon keeps it whatever the zone of the machine
  const t = new PrayerTimes(new Coordinates(place.lat, place.lng), new Date(y, m - 1, d, 12), CalculationMethod.Egyptian());
  return Object.fromEntries(PRAYERS.map(([k]) => [k, t[k]]));
}
export function clock(at) { const { hour: h, minute: m } = cairo(at); return { text: `${h % 12 || 12}:${String(m).padStart(2, "0")}`, half: h < 12 ? "ص" : "م", hm: `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`, minutes: h * 60 + m }; }
const fmt = (o, l = "ar-EG-u-nu-latn") => new Intl.DateTimeFormat(l, { timeZone: "UTC", ...o }), utc = ({ y, m, d }) => new Date(Date.UTC(y, m - 1, d));
const long = fmt({ weekday: "long", day: "numeric", month: "long", year: "numeric" }), short = fmt({ day: "numeric", month: "long" }), week = fmt({ weekday: "long" }), monthYear = fmt({ month: "long", year: "numeric" });
export const longDate = (d) => long.format(utc(d)), shortDate = (d) => short.format(utc(d)), weekday = (d) => week.format(utc(d)), monthName = (d) => monthYear.format(utc(d));
const hijriFmt = fmt({ day: "numeric", month: "numeric", year: "numeric" }, "en-u-ca-islamic-umalqura-nu-latn");
const HIJRI = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"];
export function hijri(day) { const p = Object.fromEntries(hijriFmt.formatToParts(utc(day)).map((x) => [x.type, parseInt(x.value, 10)])); return { d: p.day, m: p.month, y: p.year, name: HIJRI[p.month - 1], text: `${p.day} ${HIJRI[p.month - 1]} ${p.year} هـ` }; }
export function qibla({ lat, lng }) {
  const r = Math.PI / 180, a = lat * r, b = 21.4225 * r, e = (39.8262 - lng) * r;
  const bearing = Math.atan2(Math.sin(e) * Math.cos(b), Math.cos(a) * Math.sin(b) - Math.sin(a) * Math.cos(b) * Math.cos(e)) / r;
  const half = Math.sin((b - a) / 2) ** 2 + Math.cos(a) * Math.cos(b) * Math.sin(e / 2) ** 2;
  return { bearing: Math.round((bearing + 360) % 360), km: Math.round(2 * 6371.0088 * Math.asin(Math.min(1, Math.sqrt(half)))) };
}

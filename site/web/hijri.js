// The Hijri date of any day, by the Umm al-Qura calendar that the browser carries.
const input = document.getElementById("day"), out = document.getElementById("result");
const months = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"];
const format = new Intl.DateTimeFormat("en-u-ca-islamic-umalqura-nu-latn", { timeZone: "UTC", day: "numeric", month: "numeric", year: "numeric" });
function show() {
  const at = input.valueAsDate;
  if (!at || Number.isNaN(at.getTime())) { out.textContent = ""; return; }
  if (at.getUTCFullYear() < 1900 || at.getUTCFullYear() > 2076) { out.textContent = "اختار تاريخ بين 1900 و2076."; return; }
  const p = Object.fromEntries(format.formatToParts(at).map((x) => [x.type, parseInt(x.value, 10)]));
  out.textContent = `${p.day} ${months[p.month - 1]} ${p.year} هـ`;
}
input.addEventListener("input", show); show();

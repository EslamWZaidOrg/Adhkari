// Marks the next prayer and counts down to it. The times themselves are in the page already.
const box = document.querySelector("#now"), rows = [...document.querySelectorAll("tr[data-at]")];
const clock = new Intl.DateTimeFormat("en-US", { timeZone: "Africa/Cairo", hour: "numeric", minute: "numeric", hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit" });
const say = (n, one, two, few) => (n === 1 ? one : n === 2 ? two : n <= 10 ? `${n} ${few}` : `${n} ${one}`);
function show() {
  const p = Object.fromEntries(clock.formatToParts(new Date()).map((x) => [x.type, x.value]));
  if (`${p.year}-${p.month}-${p.day}` !== box.dataset.day) { box.hidden = true; for (const r of rows) r.classList.remove("next"); return; }
  const now = p.hour * 60 + Number(p.minute), next = rows.find((r) => r.dataset.at > now && r.dataset.prayer !== "sunrise");
  for (const r of rows) r.classList.toggle("next", r === next);
  const at = next ? Number(next.dataset.at) : Number(box.dataset.fajr) + 1440, left = at - now, h = Math.floor(left / 60), m = left % 60;
  box.querySelector("[data-name]").textContent = next ? next.dataset.name : "فجر بكرة";
  box.querySelector("[data-left]").textContent = `باقي ${[h && say(h, "ساعة", "ساعتين", "ساعات"), m && say(m, "دقيقة", "دقيقتين", "دقايق")].filter(Boolean).join(" و")}`;
  box.hidden = false;
}
show(); setInterval(show, 20000);

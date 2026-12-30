// A counter that stays on this device.
const $ = (id) => document.getElementById(id), KEY = "adhkari-tasbih";
let state = { count: 0, target: 0 };
try { const s = JSON.parse(localStorage.getItem(KEY)); if (Number.isInteger(s?.count) && Number.isInteger(s?.target)) state = s; } catch { /* a new counter */ }
function show(say = true) {
  $("count").textContent = state.count;
  $("of").textContent = !state.target ? "" : state.count >= state.target ? "وصلت لهدفك" : `من ${state.target}`;
  $("undo").disabled = $("reset").disabled = !state.count;
  if (say) try { localStorage.setItem(KEY, JSON.stringify(state)); } catch { /* counting still works */ }
}
$("tap").addEventListener("click", () => { state.count++; navigator.vibrate?.(state.count === state.target ? [60, 60, 60] : 12); show(); });
$("undo").addEventListener("click", () => { state.count = Math.max(0, state.count - 1); show(); $("tap").focus(); });
$("reset").addEventListener("click", () => { state.count = 0; show(); $("tap").focus(); });
$("target").addEventListener("input", (e) => { const n = Math.floor(Number(e.target.value)); state.target = n > 0 && n < 1e6 ? n : 0; show(); });
$("target").value = state.target || ""; $("tap").disabled = false; show(false);

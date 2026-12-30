// The site is light. Dark is a choice of the visitor, kept on this device. It runs before the page is drawn, so that nothing flashes.
(() => {
  const root = document.documentElement, KEY = "adhkari-theme";
  const set = (dark) => {
    if (dark) root.dataset.theme = "dark"; else delete root.dataset.theme;
    document.querySelector('meta[name="theme-color"]').content = dark ? "#10151C" : "#F7F3EB";
    document.getElementById("theme")?.setAttribute("aria-pressed", dark);
  };
  let dark = false;
  try { dark = localStorage.getItem(KEY) === "dark"; } catch { /* light */ }
  set(dark);
  addEventListener("DOMContentLoaded", () => {
    set(dark);
    document.getElementById("theme").addEventListener("click", () => { dark = !dark; set(dark); try { localStorage.setItem(KEY, dark ? "dark" : "light"); } catch { /* until the page closes */ } });
  });
})();

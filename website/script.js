/* Cyan1de Linux website — the only script on the page. */
(function () {
  "use strict";

  var root = document.documentElement;

  function stored(key) {
    try { return window.localStorage.getItem(key); } catch (e) { return null; }
  }
  function save(key, value) {
    try { window.localStorage.setItem(key, value); } catch (e) { /* private mode */ }
  }

  var button = document.querySelector("[data-theme-toggle]");
  var light = stored("cyan1de-theme") === "light";

  function paint() {
    root.classList.toggle("light", light);
    root.classList.toggle("dark", !light);
    if (button) {
      button.textContent = light ? "Theme: light" : "Theme: dark";
      button.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme");
      button.title = light ? "Switch to dark theme" : "Switch to light theme";
    }
    var meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute("content", light ? "#f5f6f8" : "#0a0c11");
  }

  if (button) {
    button.addEventListener("click", function () {
      light = !light;
      save("cyan1de-theme", light ? "light" : "dark");
      paint();
    });
  }

  paint();

  var menu = document.querySelector(".mobile-menu");
  if (menu) {
    menu.addEventListener("click", function (event) {
      if (event.target.closest("a")) menu.removeAttribute("open");
    });
  }
})();

/* Cyan1de Linux website — small, dependency-free behaviour layer. */
(function () {
  "use strict";

  var root = document.documentElement;
  root.classList.add("js");

  var store = {
    get: function (key) {
      try { return window.localStorage.getItem(key); } catch (e) { return null; }
    },
    set: function (key, value) {
      try { window.localStorage.setItem(key, value); } catch (e) { /* private mode */ }
    }
  };

  /* ------------------------------------------------------------------ */
  /* Liquid glass toggle                                                 */
  /* ------------------------------------------------------------------ */
  var glassButtons = Array.prototype.slice.call(document.querySelectorAll("[data-glass-toggle]"));
  var glassOn = store.get("cyan1de-glass") !== "0";

  function renderGlass() {
    root.classList.toggle("no-glass", !glassOn);
    glassButtons.forEach(function (button) {
      button.setAttribute("aria-checked", glassOn ? "true" : "false");
      var label = button.querySelector(".switch-label");
      if (label) label.textContent = glassOn ? "Liquid glass" : "Liquid glass";
      button.title = glassOn ? "Turn liquid glass off" : "Turn liquid glass on";
    });
  }

  glassButtons.forEach(function (button) {
    button.addEventListener("click", function () {
      glassOn = !glassOn;
      store.set("cyan1de-glass", glassOn ? "1" : "0");
      renderGlass();
    });
  });
  renderGlass();

  /* ------------------------------------------------------------------ */
  /* Theme toggle                                                        */
  /* ------------------------------------------------------------------ */
  var themeButton = document.getElementById("theme-toggle");
  var storedTheme = store.get("cyan1de-theme");
  var light = storedTheme === "light";

  function renderTheme() {
    root.classList.toggle("light", light);
    root.classList.toggle("dark", !light);
    if (themeButton) {
      themeButton.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme");
      themeButton.title = light ? "Switch to dark theme" : "Switch to light theme";
    }
    var meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.setAttribute("content", light ? "#eef2f7" : "#0a0c11");
  }

  if (themeButton) {
    themeButton.addEventListener("click", function () {
      light = !light;
      store.set("cyan1de-theme", light ? "light" : "dark");
      renderTheme();
    });
  }
  renderTheme();

  /* ------------------------------------------------------------------ */
  /* Mobile menu                                                         */
  /* ------------------------------------------------------------------ */
  var menuButton = document.getElementById("menu-toggle");
  var mobileMenu = document.getElementById("mobile-menu");

  function closeMenu() {
    if (!menuButton || !mobileMenu) return;
    menuButton.setAttribute("aria-expanded", "false");
    menuButton.setAttribute("aria-label", "Open menu");
    mobileMenu.classList.remove("open");
  }

  if (menuButton && mobileMenu) {
    menuButton.addEventListener("click", function () {
      var open = mobileMenu.classList.toggle("open");
      menuButton.setAttribute("aria-expanded", open ? "true" : "false");
      menuButton.setAttribute("aria-label", open ? "Close menu" : "Open menu");
    });
    mobileMenu.querySelectorAll("a").forEach(function (link) {
      link.addEventListener("click", closeMenu);
    });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape") closeMenu();
    });
    document.addEventListener("click", function (event) {
      if (!mobileMenu.classList.contains("open")) return;
      if (mobileMenu.contains(event.target) || menuButton.contains(event.target)) return;
      closeMenu();
    });
  }

  /* ------------------------------------------------------------------ */
  /* Reveal on scroll                                                    */
  /* ------------------------------------------------------------------ */
  var reveals = Array.prototype.slice.call(document.querySelectorAll(".reveal"));
  var reduceMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  if (reduceMotion || !("IntersectionObserver" in window)) {
    reveals.forEach(function (element) { element.classList.add("in"); });
  } else {
    var observer = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        entry.target.classList.add("in");
        observer.unobserve(entry.target);
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.08 });

    reveals.forEach(function (element, index) {
      element.style.setProperty("--reveal-delay", Math.min(index % 3, 2) * 70 + "ms");
      observer.observe(element);
    });
  }

  /* ------------------------------------------------------------------ */
  /* Copy buttons                                                        */
  /* ------------------------------------------------------------------ */
  document.querySelectorAll("[data-copy]").forEach(function (button) {
    button.addEventListener("click", function () {
      var text = button.getAttribute("data-copy") || "";
      var done = function () {
        button.classList.add("copied");
        button.setAttribute("aria-label", "Copied");
        window.setTimeout(function () {
          button.classList.remove("copied");
          button.setAttribute("aria-label", "Copy SHA-256");
        }, 1600);
      };

      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(done, fallback);
      } else {
        fallback();
      }

      function fallback() {
        var area = document.createElement("textarea");
        area.value = text;
        area.setAttribute("readonly", "");
        area.style.position = "fixed";
        area.style.opacity = "0";
        document.body.appendChild(area);
        area.select();
        try { document.execCommand("copy"); done(); } catch (e) { /* ignore */ }
        document.body.removeChild(area);
      }
    });
  });

  /* ------------------------------------------------------------------ */
  /* Screenshot viewer                                                   */
  /* ------------------------------------------------------------------ */
  var lightbox = document.getElementById("lightbox");
  if (lightbox && typeof lightbox.showModal === "function") {
    var lightboxImg = lightbox.querySelector("img");
    var closeButton = lightbox.querySelector(".lightbox-close");

    document.querySelectorAll("[data-lightbox]").forEach(function (link) {
      link.addEventListener("click", function (event) {
        var source = link.querySelector("img");
        event.preventDefault();
        lightboxImg.src = link.getAttribute("href");
        lightboxImg.alt = source ? source.alt : "";
        lightbox.showModal();
      });
    });

    if (closeButton) {
      closeButton.addEventListener("click", function () { lightbox.close(); });
    }
    lightbox.addEventListener("click", function (event) {
      if (event.target === lightbox) lightbox.close();
    });
  }

  /* ------------------------------------------------------------------ */
  /* Small things                                                        */
  /* ------------------------------------------------------------------ */
  var year = document.getElementById("year");
  if (year) year.textContent = String(new Date().getFullYear());
})();

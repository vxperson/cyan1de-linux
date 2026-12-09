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
  /* Pointer glow and click pulse                                       */
  /* ------------------------------------------------------------------ */
  var pulse = document.querySelector(".pointer-pulse");
  var finePointer = window.matchMedia("(pointer: fine)");
  var quietMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

  if (finePointer.matches && !quietMotion.matches) {
    var targetX = window.innerWidth * 0.7;
    var targetY = window.innerHeight * 0.28;
    var currentX = targetX;
    var currentY = targetY;
    var glowFrame = 0;
    var glowVisible = false;

    var drawGlow = function () {
      currentX += (targetX - currentX) * 0.14;
      currentY += (targetY - currentY) * 0.14;
      root.style.setProperty("--pointer-x", currentX.toFixed(1) + "px");
      root.style.setProperty("--pointer-y", currentY.toFixed(1) + "px");
      if (Math.abs(targetX - currentX) > 0.4 || Math.abs(targetY - currentY) > 0.4) {
        glowFrame = window.requestAnimationFrame(drawGlow);
      } else {
        glowFrame = 0;
      }
    };

    var scheduleGlow = function () {
      if (!glowFrame) glowFrame = window.requestAnimationFrame(drawGlow);
    };

    var showGlow = function () {
      if (!glowVisible) {
        glowVisible = true;
        root.style.setProperty("--pointer-opacity", "1");
      }
    };

    var hideGlow = function () {
      glowVisible = false;
      root.style.setProperty("--pointer-opacity", "0");
    };

    window.addEventListener("pointermove", function (event) {
      if (event.pointerType && event.pointerType !== "mouse" && event.pointerType !== "pen") return;
      targetX = event.clientX;
      targetY = event.clientY;
      showGlow();
      scheduleGlow();
    }, { passive: true });

    document.documentElement.addEventListener("mouseleave", hideGlow);
    window.addEventListener("blur", hideGlow);

    if (pulse) {
      window.addEventListener("pointerdown", function (event) {
        if (event.button !== 0) return;
        pulse.style.setProperty("--pulse-x", event.clientX + "px");
        pulse.style.setProperty("--pulse-y", event.clientY + "px");
        pulse.classList.remove("is-pulsing");
        void pulse.offsetWidth;
        pulse.classList.add("is-pulsing");
      }, { passive: true });
      pulse.addEventListener("animationend", function () { pulse.classList.remove("is-pulsing"); });
    }
  }

  /* ------------------------------------------------------------------ */
  /* Scroll: nav state and image parallax                               */
  /* ------------------------------------------------------------------ */
  var parallaxItems = Array.prototype.slice.call(document.querySelectorAll(".hero-shot, .split-shot"));
  var scrollQueued = false;

  function updateScroll() {
    scrollQueued = false;
    var y = window.scrollY || window.pageYOffset || 0;
    root.classList.toggle("page-scrolled", y > 30);

    if (quietMotion.matches || window.innerWidth < 720) {
      parallaxItems.forEach(function (item) { item.style.setProperty("--py", "0px"); });
      return;
    }

    parallaxItems.forEach(function (item) {
      var rect = item.getBoundingClientRect();
      var centre = rect.top + rect.height / 2;
      var progress = (centre - window.innerHeight / 2) / window.innerHeight;
      var shift = Math.max(-16, Math.min(16, progress * -22));
      item.style.setProperty("--py", shift.toFixed(2) + "px");
    });
  }

  function queueScroll() {
    if (scrollQueued) return;
    scrollQueued = true;
    window.requestAnimationFrame(updateScroll);
  }

  window.addEventListener("scroll", queueScroll, { passive: true });
  window.addEventListener("resize", queueScroll, { passive: true });
  updateScroll();

  /* ------------------------------------------------------------------ */
  /* Small things                                                        */
  /* ------------------------------------------------------------------ */
  var year = document.getElementById("year");
  if (year) year.textContent = String(new Date().getFullYear());
})();

# Cyan1de Linux website

Static, dependency-free site for the distro. It is laid out like a technical
manual: contents sidebar, reference tables and a screenshot index. It uses the
same palette and JetBrains Mono as the desktop, and shows the liquid-glass
language once, in the Effects comparison, rather than across the whole page.
A dark/light toggle sits in the top bar.

## Preview locally

```sh
python3 -m http.server 8000 --directory website
```

Open <http://localhost:8000/>. Everything is relative and local; there are no
external scripts, fonts or trackers.

## Screenshots

The gallery uses placeholders with figcaptions describing the exact shot to
take. Save the screenshots into `assets/shots/` using the filenames in
[`assets/shots/README.md`](assets/shots/README.md). The placeholder is replaced
automatically when the image exists.

## Deployment

**Not deployed yet.** Do not add a GitHub Pages workflow or push a Pages
configuration until requested. The site can be served from this folder as-is
when it is ready.

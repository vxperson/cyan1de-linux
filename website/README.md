# Cyan1de Linux website

Static, dependency-free site for the distro. It uses the same palette,
JetBrains Mono, 12 px panel radius and liquid-glass language as the Quickshell
desktop, with a global **Liquid glass** switch and a dark/light toggle.

## Preview locally

```sh
python3 -m http.server 8000 --directory website
```

Open <http://localhost:8000/>. Everything is relative and local; there are no
external scripts, fonts or trackers.

## Screenshots

The hero, glass section and gallery use the real desktop shots in
`assets/shots/`. Click any screenshot to open it full size. Capture notes and
the current file list live in
[`assets/shots/README.md`](assets/shots/README.md).

## Deployment

Published from `website/` by `.github/workflows/pages.yml`.

<https://vxperson.github.io/cyan1de-linux/>

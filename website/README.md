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

The feature copy follows the cyan1de desktop config (settings, launcher,
workspaces, panel, clips, portable files), and the "From the config" images
come from the config repository's GitHub Pages assets in
`assets/pages/`.

The gallery uses placeholders with figcaptions describing the exact shot to
take. Save the screenshots into `assets/shots/` using the filenames in
[`assets/shots/README.md`](assets/shots/README.md). The placeholder is replaced
automatically when the image exists.

## Deployment

**Not deployed yet.** Do not add a GitHub Pages workflow or push a Pages
configuration until requested. The site can be served from this folder as-is
when it is ready.

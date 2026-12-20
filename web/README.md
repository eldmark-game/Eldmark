# Eldmark website

The website of [Eldmark](https://github.com/eldmark-game/Eldmark), an open-source medieval-fantasy
MMORPG made with Godot 4. A static site in plain HTML, CSS and JavaScript: no framework, no build step
when it is served, no external requests (fonts, images, video and sounds are all local). The landing page
is one file; the devlog is a folder of pages under `blog/`.

The site is developed inside the main repository, in its `web/` folder, and mirrored to
[Eldmark-website](https://github.com/eldmark-game/Eldmark-website) with `git subtree` (see
[Publishing](#publishing)). Change it in the main repository, not in the mirror.

## Run it

Any static file server works. From this folder (the root of Eldmark-website, or `web/` in the main
repository):

```bash
python -m http.server 8137
```

Then open <http://localhost:8137>. Opening `index.html` straight from disk also works (all the
scripts are classic scripts, not modules), although some browsers block the sounds from `file://`.

## What is on the page

| Section | What it does | Files |
|---|---|---|
| Hero | Flythrough of the Vado Gris, the Broken Crown cracking into three shards, embers that follow the realm you pledge to | `js/embers.js`, `js/main.js` |
| Legend | Scroll-driven telling of the Broken Crown: the Flame of Eld weakens, bursts and leaves its Embers | `js/legend.js` |
| Realms | Three banners; pledging to one re-themes the whole site (`--accent`), plays its horn and changes the hero particles | `js/main.js`, `js/core.js` |
| War | Interactive map of Eldrun with a live simulation of the Ember Lines rules (adjacency, isolation, Aldcor) | `js/war-map.js`, `css/war-map.css` |
| Combat | Trial of the Parry: a one-button duel with the game's real numbers (6-tick parry window, 500 ms cooldown, 0.6 s stagger) | `js/parry.js` |
| Under the hood | Netcode lab: prediction, interpolation and lag compensation made visible, with latency and loss sliders | `js/netcode.js`, `css/netcode.css` |
| Chronicle | Before/after slider, gallery with lightbox, Devlog #0 | `js/main.js` |
| Devlog | The three latest posts of the devlog, filled from `blog/latest.js` | `js/blog.js` |
| Roadmap, open source, footer | Braziers that light up as you read, a typed terminal with copy, credits | `js/main.js` |

There is also an old secret in the footer.

## How the code is organized

- `js/core.js` is loaded first and synchronously. It defines `window.Eldmark`: language and realm
  state with change events, the string table (`addStrings`, `t`, `applyI18n`), sound (off until the
  visitor turns it on), `reducedMotion`, and two helpers (`whenVisible`, `fitCanvas`).
- `js/i18n.js` harvests the English text from the HTML (`data-i18n`, `data-i18n-html`,
  `data-i18n-attr`) and adds the Spanish. The interactive modules register their own strings.
- `js/blog.js` runs on the landing page (it fills the latest posts) and on the devlog pages (language,
  tag filter and the video player). The devlog pages carry both languages in the same file: the
  stylesheet shows the elements whose class is `lang-en` or `lang-es` and matches `<html lang>`.
- Every interactive module is an IIFE that mounts into one element, prefixes its CSS classes
  (`wm-`, `nc-`, `pt-`), pauses when it is off screen or the tab is hidden, and respects
  `prefers-reduced-motion`.
- `css/tokens.css` holds the design tokens (colors per realm, fonts, easing). The other stylesheets
  only read them.

Code style follows the rest of the project: tabs, English identifiers and comments.

## Assets

Everything in `web/assets/` is a normal git blob, like every other binary in the repo (see
`.gitattributes`), so the site works from a plain checkout and on GitHub Pages. Keep it small:
images as WebP around 1600 px wide, video as short H.264 loops without audio.

- `img/`, `video/`: in-game captures of the Vado Gris (CC BY 4.0, like the rest of the project's
  original assets).
- `icons/`, `sfx/`: copies of the game's own icons and sound effects (CC BY 4.0).
- `fonts/`: Latin subsets of Cinzel, IM Fell English SC and Noto Sans (SIL OFL 1.1, licenses next
  to them).

## Devlog

The devlog is the developer blog: one post per batch of work, in English and Spanish, with the captures
of the batch. The sources are Markdown files in `docs/blog/` (outside the site, next to the other
documents); `tools/web/build_blog.py` turns them into the pages under `web/blog/`:

| Output | What it is |
|---|---|
| `blog/index.html` | The list of posts, with a tag filter |
| `blog/<slug>/index.html` | One page per post, both languages in the same file |
| `blog/rss.xml` | The feed, with the English titles and summaries |
| `blog/latest.js` | The three latest posts, read by the landing page |

The pages are committed, so the site still has no build step when it is served. The `Pages` workflow
runs `python3 tools/web/build_blog.py --check` before uploading: if `web/blog/` is not the output of
`docs/blog/`, the deploy stops.

To write a post:

```bash
python tools/web/build_blog.py --new 2027-01-10-my-batch --title-en "Title" --title-es "Título"
# edit docs/blog/2027-01-10-my-batch.md: front matter, then one "::en" and one "::es" section
python tools/web/blog_images.py <capture.png> 2027-01-10_my_batch --crop X0,Y0,X1,Y1   # optional
python tools/web/build_blog.py
```

The front matter keys, the Markdown subset and the path rules are in the docstring of
`tools/web/build_blog.py`. A post with `draft: true` stays out of the site. Paths that start with
`assets/` are relative to `web/`; a link to another post is `../<other-slug>/`.

Captures come from the capture bench (`tools/quality/`) and usually live in `Eldmark-capturas/`, next
to the repository. `tools/web/blog_images.py` writes `web/assets/blog/NAME.webp` (at most 1600 px
wide) and its `_sm` thumbnail (720 px); it is the only tool of the site that needs Pillow. Crop the
windows and HUD pieces: at 1600 px the text of a window that takes a third of a 1920 × 1080 frame is
too small to read.

## Publishing

The site is published on GitHub Pages at **https://eldmark-game.github.io/**, from the
[eldmark-game](https://github.com/eldmark-game) organization: `eldmark-game.github.io` is its user
site, so the website is the whole root of the `eldmark-game/eldmark-game.github.io` repository. The
same site is also published from the main repository at **https://eldmark-game.github.io/Eldmark/**.

In both cases the source of truth is this folder inside the main repository: the `Pages` workflow
(`.github/workflows/pages.yml`) uploads `web/` as it is, with no build step, and it runs on every
push to `main` that touches `web/`. It can also be run by hand from the Actions tab.

The organization site is a mirror, so it has to be published by hand after each change to `web/`.
Run this from the main repository's root:

```bash
tools/web/publish_site.sh
```

The script splits `web/` into its own history and pushes it on top of the current site, without
forcing anything and without deleting branches. `tools/web/publish_site.sh --dry-run` shows what it
would push.

The page is ready for any static host too: this folder is the site root (`.nojekyll` tells GitHub
Pages to serve it as is). The links to the game's code point to `github.com/eldmark-game/Eldmark`.

The site is also mirrored to [Eldmark-website](https://github.com/eldmark-game/Eldmark-website) with
`git subtree`. To update that mirror after committing changes to `web/` in the main repository, run
this from the main repository's root:

```bash
git subtree push --prefix=web https://github.com/eldmark-game/Eldmark-website main
```

The `.gdignore` file only matters inside the main repository, where it keeps Godot from importing
the site.

## License

- Code (HTML, CSS, JavaScript): MIT, see [LICENSE](LICENSE).
- Images, video, icons and sounds made by the Eldmark project: CC BY 4.0
  (credit: Eldmark contributors, https://github.com/eldmark-game/Eldmark).
- Fonts in `assets/fonts/`: SIL Open Font License 1.1, each with its `OFL-*.txt`.

The full licensing notes are in the main repository's
[LICENSE-ASSETS.md](https://github.com/eldmark-game/Eldmark/blob/main/LICENSE-ASSETS.md).

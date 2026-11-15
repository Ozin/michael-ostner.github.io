# Notes: design

Date: 2026-11-14 · Branch: `jekyll` · Status: draft for Michael's approval
Renamed from "Lab notes" to "Notes" at Michael's request on 2026-11-15.

## Intent

Michael wants a small notes section ("Notes") on
www.michael-ostner.consulting. In his words, its goals are:

- **a)** keep a record of experiments and things nice to know,
- **b)** a future Michael or a future agent can pick up from a note without
  re-exploring,
- **c)** as a side effect, a client who visits thinks he makes cool stuff.

(a) and (b) are the purpose; (c) is a welcome side effect. The first note is a
terminal graphics experiment: pixel-art characters for a terminal dashboard,
drawn with Unicode half blocks and then with the Kitty graphics protocol
through tmux into Ghostty.

## Goals

- A `/notes/` index and one page per note, both looking like part of the
  existing consulting site.
- Notes are written in Markdown, so Michael and agents can add one easily.
- Every note has the same two halves: a readable story, then a fixed
  "Pick up from here" handoff section (see below).
- One bash script gives access to every local function (preview, build, new
  note).
- The first note, about the terminal graphics experiment, is written and ready
  to publish.

## Non-goals

- No change to the content of `index.html` and `imprint.html`; the only edit
  there is a "Notes" link in the header nav.
- No conversion of the existing pages to Jekyll layouts. They stay
  hand-written HTML (Jekyll copies files without front matter unchanged).
- No comments, analytics, newsletter, search, pagination, tag pages or
  archive pages.
- No CI pipeline, no GitHub Actions, no change to how GitHub Pages deploys
  (branch build from `main`).
- No dark mode (the site has none).

## Anti-goals (failure even if it technically works)

- **References to Michael's computer** in published content: no local paths,
  usernames, hostnames, config files, screen geometry or tmux window numbers.
  Tool versions (e.g. Ghostty 1.3.1) are fine.
- **Details of the private project** the graphics are for. It gets one line:
  "a terminal dashboard for my Claude Code sessions".
- **Looking like a separate blog** with its own theme.
- **Showing gaps**: nothing that makes a quiet notes section look abandoned
  (monthly archives, post counts per year, big dates).
- **Installing tools on the host.** The host needs only bash and podman (both
  present). Ruby, gems and Jekyll run in a container.
- **Claims the experiment didn't establish**, e.g. stating a predicted
  problem as observed.

## Constraints

- GitHub Pages builds the `main` branch from the repo root with its built-in
  Jekyll (the `github-pages` gem; Jekyll 3.10.x at the time of writing — check
  pages.github.com/versions). Only GitHub's whitelisted plugins work. This is
  a branch build, not "GitHub Actions" mode: the repo has no workflow file,
  which Actions mode requires, and the live site already shows Jekyll
  behaviour (`/imprint` resolves without `.html`; `README.md` is not
  rendered). Pages ignores the repo's `Gemfile`; the `Gemfile` only serves the
  local container, which mirrors Pages via the `github-pages` gem.
- Custom domain `www.michael-ostner.consulting` (file `CNAME`); canonical URLs
  use `https://www.michael-ostner.consulting/`.
- The repo is public: everything pushed, including docs and drafts, is
  visible on GitHub.
- Jekyll would otherwise publish repo files such as `docs/`, `README.md`,
  `LICENSE.md`, `CLAUDE.md`, the script and `Gemfile`; `_config.yml` must
  exclude them. `README.md` and `LICENSE.md` are
  published today (200) and become 404 after the merge (intended).
- Existing styling lives in `style.css`: colour tokens on `:root`, TimeBurner
  for headings, header and footer (uppercase), sticky header and footer,
  `main > *` limited to 60ch. Notes reuse it; note-specific CSS is added to
  `style.css` or a small extra file.
- The hand-written `sitemap.xml` lists two URLs; notes must appear in it
  automatically.
- Host: Linux, podman 5.8 (rootless), bash. The script must not break where
  SELinux is enforcing.
- The `github-pages` gem pins an old Jekyll and needs a matching Ruby (pick
  a `ruby` image version the current gem set supports, e.g. 3.3, and verify
  that `./site.sh build` works before building anything on top).

## Approaches

1. **Jekyll as GitHub Pages already runs it** — chosen by Michael. Notes are
   Markdown; one layout reuses the site's header, fonts and footer; the
   index is generated. Pushing to `main` publishes, as today. Costs: Jekyll's
   Liquid templating, and a container for local preview.
2. **Hand-written HTML per note** — rejected. No tools, but every note repeats
   head, header and footer, and the index and sitemap are kept by hand; that
   drifts after a few notes, and agents forget the index.
3. **Another generator (Eleventy, Hugo, Astro) via GitHub Actions** —
   rejected. Most control, but adds a toolchain, a build pipeline and a new
   deploy path; too much for a handful of notes.

External platforms (Medium, dev.to) were dropped early: they add nothing to
the site's credibility and a future agent can't read them from the repo.

## Decided

### Name and place

- Section name **Notes**, URL `/notes/`, each note at
  `/notes/<slug>/`.
- URLs end in a slash (`/notes/`, `/notes/<slug>/`); canonical, sitemap and
  feed URLs use exactly that form with `https://www.michael-ostner.consulting`.
  The two existing sitemap entries (`/` and `/imprint`) stay as they are.
  *(Builder's call, made in review.)*
- A "Notes" link in the header nav of `index.html`, `imprint.html` and the
  new layout, in the same position everywhere: Who we are · Notes ·
  Contact us · Imprint. Pages other than the home page link the home-page
  sections as `/#who-we-are` and `/#contact-us` (as `imprint.html` already
  does); `index.html` keeps its `#…` links. *(Builder's call, made in
  review.)*
- Work happens on branch `jekyll`. Merging into `main` publishes, and that
  merge is Michael's approval; no separate draft step is needed for this first
  note. Nothing is pushed without his go-ahead.
- For later notes, `published: false` in the front matter keeps a note off
  the live site while it sits on `main`; `./site.sh serve` shows unpublished
  and future-dated notes, `./site.sh build` builds like production.
  `_config.yml` sets `timezone: Europe/Berlin` so a note dated today is not
  treated as future-dated. *(Builder's call, made in review.)*

### A note

Front matter: `title`, `date`, `summary` (one line, used on the index and as
meta description), `tags` (a few lowercase words).

Body, in this order:

1. **The story** — for anyone. First person as Michael. What he wanted and
   why, what was tried, what it looks like (pictures), the verdict and why.
   Says plainly that the work was done together with Claude Code.
2. **`## Pick up from here`** — for future Michael or an agent. Always these
   subheadings, in this order, so an agent can jump straight to them:
   - `### Status` — decided / open / abandoned, in one or two lines.
   - `### Environment` — tool versions the findings were tested with.
   - `### Findings` — each fact or root cause with its fix.
   - `### Dead ends` — what was tried or ruled out, and why.
   - `### Code` — short snippets inline; no downloadable scripts.
   - `### Open` — what is still unanswered.

Sketch:

```
LAB NOTES · 14 Nov 2026 · terminal · tmux · pixel art

Pixel art in the terminal: half blocks vs. Kitty graphics
──────────────────────────────────────────────────────
  story … pictures … verdict

Pick up from here
  Status · Environment · Findings · Dead ends · Code · Open
```

### Index page `/notes/`

Newest first. Each entry: title (link), small date, summary, tags. One short
intro line saying what notes are. No pagination or archive.

### Look

Same header, footer, fonts and colours as the rest of the site. Code blocks
highlighted (Rouge, which GitHub Pages ships) with colours that fit the
site's palette. Pixel-art images are shown scaled up with
`image-rendering: pixelated` so they stay crisp. Notes get canonical, Open
Graph and Twitter meta like the existing pages.

### RSS

An Atom feed via `jekyll-feed` (whitelisted). Builder's choice whether to link
it visibly.

### The script `site.sh`

One bash script at the repo root. Everything runs in a podman container; gems
are cached in a named volume so only the first run is slow. Local gem versions
match GitHub Pages (via the `github-pages` gem) so the preview matches
production.

| Command | Does |
|---|---|
| `./site.sh` / `./site.sh help` | lists the commands |
| `./site.sh serve` | preview at http://localhost:4000 with live reload, including unpublished and future-dated notes |
| `./site.sh build` | one-off build; non-zero exit on errors (run before committing) |
| `./site.sh new "Title"` | creates a note file with front matter and the fixed headings, prints its path |

The builder may add a small extra command (e.g. `clean`) if it earns its
place; the list should stay short.

### Writing guide for agents

A `CLAUDE.md` at the repo root (excluded from the site) covering: the note
structure and fixed headings, the anti-goals (above all: nothing about the
host machine), where images go, using `./site.sh`, and running
`./site.sh build` before committing.

### The first note

Working title: "Pixel art in the terminal: half blocks vs. Kitty graphics".

Story arc, agreed with Michael:

1. The wish: a terminal dashboard (TUI) for his Claude Code sessions, with
   small pixel-art characters showing what each agent is doing.
2. Half blocks first, because they simply work everywhere: `▀` with a 24-bit
   foreground (upper pixel) and background (lower pixel) colour = 1×2 pixels
   per cell. Sprites: a chibi coder at a desk, side view, 22×24 px, in four
   states (working, waiting, idle, done).
3. He wanted denser graphics. Finer block characters allow only two colours
   per cell (colour fringes); Ghostty doesn't draw Sixel. For Ghostty + tmux
   that leaves the Kitty graphics protocol: real pixels.
4. It didn't work through tmux (root causes below).
5. Workarounds made it work: at half zoom a desk takes 11×6 cells instead of
   22×12, a quarter of the area.
6. Do we use it? Not now: it's fragile, fails silently, and a half-block
   fallback is needed anyway. Maybe later: sprites are drawn on a canvas
   separately from rendering, so Kitty can come back as an opt-in renderer
   without redrawing any art.

Facts for the "Pick up from here" half (from the experiment's own notes):

- **Environment:** Ghostty 1.3.1, tmux 3.7c, Python standard library only.
- **Root cause 1 — tmux drops passthrough during redraws.** With
  `allow-passthrough on`, tmux drops passthrough output while a pane redraw is
  pending; the alternate-screen switch at start triggers one, so the first
  uploads never reached the terminal. In a recording, 13 of 193 row uploads
  were dropped around zoom switches with `on`, none with `all`. Fix:
  `allow-passthrough all` and re-send everything shortly after start. (With
  the other fixes in place, `on` worked in practice on Michael's screen.)
- **Root cause 2 — tmux strips placeholder diacritics on redraw.** tmux keeps
  the Unicode placeholder diacritics (which encode the image row/column) in
  its grid, but when it redraws a line from the grid it sends the placeholders
  without them (about 97% of placeholder output in a split pane). Ghostty then
  infers row 0 for every line, so every line shows the top strip of the image.
  A checkerboard test image hid this, because all its rows look alike. Fix:
  one image per terminal row (e.g. 22×1 cells), re-uploading only rows that
  changed.
- **Root cause 3 — stale virtual placements in Ghostty.** Re-transmitting an
  image under an id that is already in use leaves the old virtual placement
  behind; after a zoom change Ghostty used the stale one (old width). Fix:
  delete the id before re-uploading (`a=d,d=I`) or use fresh ids. Confirmed
  on screen (zoom switching worked after the fix).
- **Classic placements land at the wrong spot in tmux** (tmux's outer cursor
  position). Use Unicode placeholders instead.
- **Blur:** Ghostty scales images smoothly; pre-scale nearest-neighbour to the
  exact cell pixel size to keep pixel art crisp.
- **Why not now:** no visual gain at 1× zoom (the two looked identical); four
  workarounds, two of which only showed up on the real screen and not in
  recordings; failures are silent (no error replies through tmux); each
  Ghostty window has its own image storage, so a newly attached window would
  need a full re-send — **expected, not observed**; a half-block fallback is
  needed anyway, which means two renderers.
- **Dead ends / alternatives:** quadrants (2×2), sextants (2×3), octants (2×4)
  give more pixels but only two colours per cell; Sixel passes through tmux
  but Ghostty 1.3.1 doesn't render it; font size is per terminal, so tmux
  panes can't use a smaller font.
- **Libraries looked at:** chafa, timg, textual-image, term-image,
  ratatui-image. None claims to handle tmux redraws, diacritic stripping or
  lost uploads; Kitty's own docs warn the protocol may not work inside
  multiplexers. This came from a quick web survey; before publishing any
  specific claim or quote about a third-party project, verify it against the
  project's docs or drop it.
- **Code snippets:** the half-block renderer (a few lines) and the Kitty
  upload with Unicode placeholders, one image per row and delete-before-upload.
  Snippets are rewritten to be self-contained, with no local paths.
- **Pictures:** PNG stills of the four states, exported with the experiment's
  own `--png` option. Optional: a picture comparing the desk at 1× and ½ zoom.

The experiment's scripts and notes live outside this repo. The builder is the
Claude Code session that wrote this design; it can message the graphics
session (the Claude Code session that ran the experiment) directly, and has
web access for checking third-party claims. Order:

1. Build the site machinery (script, config, layouts, index) first; it doesn't
   depend on the note.
2. Ask the graphics session for the PNG stills (and the optional zoom
   comparison). If it isn't reachable, export them with the experiment's
   `--png` option directly.
3. Write the note from the facts above.
4. Send the draft to the graphics session to fact-check; fix what it flags.

## Left to the builder

- Jekyll collection (`_notes/`) vs. `_posts/`; permalinks must be
  `/notes/<slug>/`.
- Container image (an official `ruby` image plus the `github-pages` gem is the
  obvious choice), volume names, whether to commit `Gemfile.lock`.
- How the header is shared between the new layouts (`_includes`).
- How the sitemap lists notes (e.g. turning `sitemap.xml` into a Liquid
  template that keeps the two existing entries).
- Exact markup, spacing and highlight colours within the existing style.
- Where note images live (e.g. `assets/notes/<slug>/`).

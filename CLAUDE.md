# Working on this site

This repo is the site www.michael-ostner.consulting, built by Jekyll. Notes (`/notes/`) are Markdown files in `_posts/`; do not change the other pages or `style.css` for a note. The repo is public: everything you commit is visible, including unpublished notes.

## The other pages

- German at `/`, English at `/en/`. A page and its translation name each other in `alt:`; change both together, with the same facts.
- `index.html`, its counterpart under `en/`, and the German-only `imprint.html` and `datenschutz.html` share `_layouts/`, `_includes/`, `_data/nav.yml` and the one `style.css`.
- No JavaScript, no cookies, nothing loaded from other hosts: `datenschutz.html` says so. The build checks scripts, foreign resources, internal links and anchors.
- Notes are written in English only. `/notes/` lists them in English, `/notizen/` in German; both use `_includes/note-list.html`.
- Published URLs stay valid, including `/imprint`, `/imprint.html` and the anchors `/#who-we-are` and `/#contact-us`.
- Clients are not named. State only what can be verified; credit team results to the team.
- Set `linkedin_url` in `_config.yml` to show the LinkedIn link in the contact section.
- Fonts (Jura, Figtree) are served from `fonts/`, with their licences next to them.

## What Notes are for

- Keep a record of experiments and things nice to know.
- Let a future Michael or a future agent pick up from a note without re-exploring.
- As a side effect, a visiting client sees that Michael makes cool stuff.

The first two are the purpose; the third is a welcome side effect, not a goal to write towards.

## Starting a note

Run `./site.sh new Title words` (quotes optional). It creates `_posts/<date>-<slug>.md` from `_templates/note.md` and prints the path. Fill in the front matter: `summary` (one line, shown on the index and used as meta description) and `tags` (a few lowercase words).

## The two halves

1. The story, for anyone. First person as Michael: what he wanted and why, what was tried, what it looks like (pictures), the verdict and why.
2. `## Pick up from here`, for future Michael or an agent. Always these six headings, in this order, nothing added (the build checks this):
   - `### Status`: decided, open or abandoned, in one or two lines.
   - `### Environment`: tool versions the findings were tested with.
   - `### Findings`: each fact or root cause with its fix.
   - `### Dead ends`: what was tried or ruled out, and why.
   - `### Code`: short snippets inline; no downloadable scripts.
   - `### Open`: what is still unanswered.

## Voice

First person, as Michael. Say plainly where the work was done together with AI. Write "AI" or "the agent" in running text, not a product name, unless the note is about that product. Plain and concrete; no hype.

Don't quote Michael's own reactions as verdicts or praise (not: My verdict: "Looks gorgeous."). State what worked or what was observed instead (e.g. "After that, zoom switching worked.").

## Rules

- Nothing about the host machine: no local paths, usernames, hostnames, config file locations, screen geometry or window numbers. Tool versions are fine. The build rejects some of these, but not all; check yourself.
- Private projects get one line of description at most, for example "a terminal dashboard for my AI coding sessions". No details.
- Do not state a prediction as an observation. If something is expected but was not seen, say "expected, not observed".
- Verify every claim or quote about a third-party project against its docs, or drop it.
- Nothing that makes a quiet section look abandoned: no archives, counts per year or big dates.
- Never put `{{` or `{%` in a note outside `{% raw %}...{% endraw %}`: Liquid would eat it, including inside code blocks. The build rejects it.
- Fill in `summary` before committing: a published note with an empty summary fails the build.
- Do not rename a published note's file: the filename slug is the URL. To backdate a note, rename the file and edit `date:` together.
- Give every image `width` and `height` attributes, as the first note does.
- No comments, analytics, search, pagination or tag pages.

## Images

Put images in `assets/notes/<slug>/` and reference them as `/assets/notes/<slug>/name.png`. Pixel art gets `{: .pixel}` after the image, so it is scaled crisply:

    ![A chibi coder at a desk](/assets/notes/<slug>/working.png){: .pixel}

## Parking a note

Add `published: false` to the front matter to keep a note off the live site. `./site.sh serve` still shows it, with future-dated notes.

## Before committing

- Run `./site.sh build`. It builds like production and runs the checks.
- When you change `site.sh`, the layouts or the checks, also run `bash tests/test-site.sh`.
- Merging to `main` publishes the site. Do not push or merge without Michael's go-ahead.
- Every note page says "Written with AI." (from `_layouts/note.html`), and `/notes/` and `/notizen/` say the same. German pages say "KI", English ones "AI". Keep it that short: no explanation, no apology, but don't remove it.
- A note goes live only after Michael has read it; until then keep `published: false`.

## Other commands

`./site.sh serve` previews at http://127.0.0.1:4000/notes/ with live reload. Only bash and podman are needed on the host; Ruby and Jekyll run in a container.

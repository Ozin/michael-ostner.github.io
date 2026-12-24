---
title: "Pixel art in the terminal: half blocks vs. Kitty graphics"
date: 2026-11-14
summary: "Half blocks just work. Kitty graphics through tmux into Ghostty works too, but only with four workarounds, so it waits on the shelf."
tags: [terminal, tmux, ghostty, pixel-art]
---

I'm building a terminal dashboard for my AI coding sessions, and I wanted it to show what each agent is doing with a small pixel-art character instead of a status word.

I did this together with an AI coding agent: I said what I wanted and judged what I saw on my screen; the agent wrote the scripts and dug into why things broke. "We" below means the two of us.

## Half blocks first

We started with half blocks, because they simply work. The character `▀` fills the upper half of a terminal cell: its foreground colour is the upper pixel, the background colour the lower one, each any 24-bit colour. One cell, two pixels. A transparent pixel is just the terminal's own background, and since it's all coloured text, tmux handles it like any other output.

After a few rounds of styles, I picked a chibi coder at a desk, seen from the side: 22×24 pixels, so 22 columns by 12 rows. The state shows in the pose and on the monitor, not just in a colour:

![Four pixel-art coders at their desks, seen from the side: typing at code; turned to the viewer under an exclamation mark, amber screen; dozing under a "z", dark screen; smiling at a green check mark.](/assets/notes/terminal-pixel-art/states.png){: .pixel width="588" height="168"}

*Working, waiting (for me), idle, done.*

## More pixels: Kitty graphics

Early on, I also wanted denser graphics: more desks side by side, or more detail in each.

Finer block characters (up to 2×4 pixels per cell) give more pixels, but still only two colours per cell, so a sprite with outline, skin, hair and shirt gets colour fringes. Sixel would pass through tmux, but Ghostty, my terminal, doesn't draw it. For Ghostty with tmux, that leaves the Kitty graphics protocol: real pixels.

The catch is tmux, which sits between my programs and Ghostty. Kitty's docs offer [Unicode placeholders](https://sw.kovidgoyal.net/kitty/graphics-protocol/#unicode-placeholders) for exactly that and name tmux as an example: upload the image once, wrapped so that tmux passes it on, then print a placeholder character in every cell where it should appear. To tmux that's ordinary text; Ghostty paints the image in its place.

## Nothing on screen

The first version showed nothing. No desks, no error.

The agent started a separate tmux server, recorded every byte tmux passed on to the terminal and compared it with what the script had written. Two problems were stacked on top of each other:

- **tmux dropped the first images.** With `allow-passthrough on`, the first uploads never left tmux; with `all`, they did. Our best explanation is that tmux skips passed-through output while a pane redraw is pending, and the switch to the alternate screen at start causes one. Fix: re-send everything shortly after start, and use `all`.
- **tmux lost the row numbers.** Each placeholder carries combining marks that say which row and column of the image it shows. When tmux redraws a line, it sends the placeholders without them, and Ghostty assumes row 0: every line showed the top strip of the desk. Our test image, a checkerboard, looks the same in every row, so it had hidden this completely. Fix: one image per terminal row instead of one per desk, so that "row 0" is always right.

Then the desks appeared. At 1× zoom they looked exactly like the half blocks, which makes sense: same pixels, same size. The gain is in zooming out: at half zoom a desk takes 11×6 cells instead of 22×12, a quarter of the area.

![One pixel-art desk twice over a grid of terminal cells: on the left 22 cells wide and 12 high, on the right 11 by 6.](/assets/notes/terminal-pixel-art/zoom.png){: width="740" height="520"}

*One desk on my terminal's cells (20×40 pixels each, grid behind), rendered at real screen-pixel size. Left: 1×, the size half blocks give, 22×12 cells. Right: Kitty graphics at ½, 11×6 cells.*

Zoom brought a third problem: after a switch, rows got mixed up or didn't stay at the new zoom level. A recording showed tmux losing some uploads under `on`, but `all` didn't help on my screen, and a recording only shows what tmux sends, not what Ghostty draws. What fixed it was deleting an image id before re-uploading into it. The likely cause is a stale placement left behind in Ghostty; we didn't verify that. After that, zoom switching worked.

That's four workarounds in all. In the end `on` worked on my screen too, but `all` is the safe setting.

## Do I use it?

Not now. At the size I need today, it looks the same as half blocks. It rests on workarounds for behaviour that neither tmux nor Ghostty promises to keep, and when it breaks, it breaks silently: a blank desk, not an error. The images live in the terminal, not in tmux, so a freshly attached Ghostty window presumably starts without them: blank desks until everything is re-sent. I haven't tested that. And I need half blocks as a fallback anyway, which means two renderers to maintain.

I also asked whether a library already solves this. Several support Kitty graphics inside tmux in some form, but none of their READMEs mentions the problems above. In a [chafa issue](https://github.com/hpjansson/chafa/issues/241) about images not being cleared in tmux, its maintainer called it a tmux bug and said tmux "wants a bigger overhaul". A different problem from ours, but tmux's image handling has rough edges elsewhere too.

Maybe later. The sprites are drawn onto a pixel canvas first and turned into terminal output in a separate step, so Kitty graphics can come back as an opt-in renderer, at half zoom for more desks per row, without redrawing any of the art.

So: half blocks for now. Kitty graphics works on Ghostty 1.3.1 with tmux 3.7c, thanks to four workarounds, and waits on the shelf.

## Pick up from here

### Status

Decided: half blocks. Kitty graphics with Unicode placeholders works in Ghostty 1.3.1 inside tmux 3.7c with the workarounds below; not built into the dashboard, kept as a possible opt-in renderer at ½ zoom.

### Environment

- Ghostty 1.3.1 as the terminal, tmux 3.7c inside it; the script ran in a split pane.
- Terminal cells were 20×40 px (HiDPI). That set the image sizes (440×40 px per row at 1×) and the chunking: each row upload needed 2 chunks.
- Python 3, standard library only (`zlib` and `base64` for the images, no imaging library).

### Findings

**Half blocks**

- `▀` (U+2580) with `ESC[38;2;R;G;Bm` for the upper pixel and `ESC[48;2;R;G;Bm` for the lower one: 1×2 pixels per cell, any colour per pixel. The densest mode that keeps a free colour per pixel.
- Transparent pixels: reset (`ESC[0m`) so the terminal background shows. Only the lower pixel set: `▄` (U+2584) in the foreground colour.
- A 22×24 px sprite is 22 columns × 12 rows.
- Draw sprites onto a pixel canvas and render it in a separate step. Both renderers then share the art.

**Kitty graphics through tmux**

- Wrap every graphics escape in tmux's DCS passthrough: `ESC P tmux;`, the escape with every `ESC` doubled, `ESC \`. The pane needs `allow-passthrough` set to `on` or `all` (e.g. `tmux set -p allow-passthrough all`).
- **Classic placements** (image drawn at the cursor) land at a random-looking spot inside tmux, most likely tmux's own cursor position on the outer terminal. Use Unicode placeholders instead.
- **[Unicode placeholders](https://sw.kovidgoyal.net/kitty/graphics-protocol/#unicode-placeholders):** upload with `a=T,U=1` (a virtual placement; `c`, `r` = size in cells), then print U+10EEEE once per cell, each followed by a row and a column diacritic (from kitty's [rowcolumn-diacritics.txt](https://github.com/kovidgoyal/kitty/blob/master/gen/rowcolumn-diacritics.txt)), with the image id as foreground colour. The experiment used 256-colour ids from 100 up (`ESC[38;5;<id>m`); a probe showed 24-bit ids working too, in and outside tmux. Kitty's docs describe placeholders as allowing images "inside any host application that supports Unicode, foreground colors (tmux, vim, weechat, etc.)", provided escape codes can be passed through.
- **Root cause 1: tmux drops passthrough under `allow-passthrough on`.** Observed: under `on` the first uploads never left tmux; under `all` they did. Our best explanation, not checked in tmux's source: tmux skips passthrough while a pane redraw is pending; the alternate-screen switch at start causes one, and heavy output may too (the script rewrote the whole screen at 8 fps). tmux's man page only says that `all` also allows passthrough from panes that aren't visible. An earlier recording showed tmux losing 13 of 193 uploads under `on` (a 9-second run with three zoom switches, first frame included); under `all`, 185 of 185 arrived. Fix: re-send everything a few frames after start, and use `allow-passthrough all`. With the final version `on` worked on screen, but it was never measured again.
- **Root cause 2: tmux strips the placeholder diacritics on redraw.** tmux keeps the row/column diacritics in its grid, but when it redraws a line from the grid it sends the placeholders without them: about 97% of all placeholder output in the split pane. Ghostty then infers row 0 for every line, so each line shows the image's top strip. Fix: one image per terminal row (`r=1`, e.g. 22×1 cells per desk row at 1×), so row 0 is always right; re-upload only rows that changed. A checkerboard test image hides this bug, because its rows look alike: test with an image whose rows differ.
- **Root cause 3: zoom switches garbled rows; deleting the id before re-uploading fixed it.** After a zoom change, rows were mixed up or didn't stay at the new zoom level. Under `all`, tmux delivered every upload (`client_discarded` was 0), so the glitch was on Ghostty's side, where recordings can't see. Fix: delete the id first (`a=d,d=I,i=<id>`); confirmed on screen (zoom switching worked afterwards). Fresh ids should work too (untested). Likely cause: re-transmitting under an id in use leaves a stale virtual placement behind, which Ghostty then draws at its old size (not verified in Ghostty).
- The working version used two ids per row (double buffering): delete and upload into the hidden id, then switch the placeholders' colour to it.
- **Blur:** Ghostty scales images smoothly (a 16×12 px test image over 8×3 cells looked blurry). Pre-scale nearest-neighbour to the exact pixel size of the cells and pad with transparency to whole cells. `cell_size()` (see Code) reads `TIOCGWINSZ` on stdout with integer division (`xpixel // cols`, `ypixel // rows`); inside tmux this gave the real 20×40 px. Without a reported pixel size it guesses 10×20, and the script said so on its status line.
- **Zoom:** each art pixel becomes a p×p block of screen pixels, p = max(1, round(zoom × cell_h / 2)). So 1× = half a cell height per art pixel = the half-block size, and it looked identical to half blocks. A w×h px sprite takes ceil(w·p / cell_w) × ceil(h·p / cell_h) cells, padded with transparency to whole cells (art bottom-left). ½ needs a quarter of the cells (11×6 instead of 22×12). The only gains are density (smaller desks) or more detail (redrawn, higher-resolution sprites).
- **Failures are silent:** a lost upload or a wrong placement shows as a blank or wrong row, with no error anywhere.
- **Why not now:** no visual gain at 1×; four workarounds for behaviour neither tmux nor Ghostty promises to keep; silent failures; images live in the terminal, not in tmux, so a newly attached Ghostty window presumably starts without them and needs a full re-send (not tested); a half-block fallback is needed anyway, which means two renderers.

**How we found these**

- A probe script with four static 16×12 px test images (classic placement; placeholders with a 256-colour id; zlib-compressed RGBA; a 24-bit id), run in a plain Ghostty window and inside tmux. It showed that Ghostty draws placeholders and that classic placements land wrong in tmux.
- A private tmux server (`tmux -L <name> -f <config>`), the same size as the real screen, with the script in a split pane.
- A client attached through a Python pty, its pixel size set via `TIOCSWINSZ`, recording every byte tmux sent.
- In the recording: count graphics commands (`ESC _ G`) and placeholders with vs. without diacritics.
- `tmux capture-pane -p -e` shows tmux's own grid (the diacritics were still there). `tmux list-clients -F '#{client_discarded}'` shows whether tmux threw away output for the real client (it was 0).
- Limit: a recording shows what tmux sends, not what Ghostty draws. That's why root cause 3 never showed up in one.

**Libraries** (from their own docs; none was tried):

- [chafa](https://github.com/hpjansson/chafa): since 1.14.0 offers `--passthrough=<auto|none|screen|tmux>`; 1.18.0 notes "improved detection of ghostty inside tmux". In issue [#241](https://github.com/hpjansson/chafa/issues/241) its maintainer called an image-clearing glitch a tmux bug and said tmux "wants a bigger overhaul".
- [timg](https://github.com/hzeller/timg): README says high-resolution images work in tmux 3.3+ only in a kitty terminal, using "workarounds", with `-pk` set explicitly.
- [textual-image](https://github.com/lnqs/textual-image): README lists tmux support for the Kitty graphics protocol as "Via passthrough", rated as working partially, and asks for `set -g allow-passthrough on`.
- [ratatui-image](https://github.com/ratatui/ratatui-image): its Kitty renderer uses Unicode placeholders (U+10EEEE); a 2024 PR ([#39](https://github.com/ratatui/ratatui-image/pull/39)) fixed Kitty-in-tmux handling.
- [term-image](https://github.com/AnonymouX47/term-image): README makes no tmux claim.
- None of these READMEs mentions tmux stripping placeholder diacritics on redraw, lost uploads during redraws, or stale placements.

### Dead ends

- **Quadrant, sextant and octant characters** (2×2, 2×3, 2×4 pixels per cell; Ghostty draws them natively): more pixels, but only two colours per cell, so multi-colour sprites get colour fringes. Fine for two-tone art.
- **Sixel:** tmux can pass it through, but Ghostty 1.3.1 doesn't render Sixel.
- **A smaller font for the dashboard pane:** font size is per terminal, so tmux panes can't differ. A separate Ghostty split outside tmux could use one; not pursued.
- **One image per desk** (the first Kitty design): breaks on root cause 2.
- **Classic placements** inside tmux: wrong position, see Findings.
- **A checkerboard as test image:** looked right inside tmux and hid root cause 2.
- **`allow-passthrough all` against the zoom glitch:** changed nothing on screen; delete before re-upload fixed it (root cause 3).

### Code

Half blocks: pixels in, one string per terminal row out.

```python
UPPER, LOWER = "\u2580", "\u2584"  # ▀ ▄
RESET = "\x1b[0m"

def fg(c): return "\x1b[38;2;%d;%d;%dm" % c
def bg(c): return "\x1b[48;2;%d;%d;%dm" % c

def render(px):
    """px: rows of (r, g, b) or None (transparent), an even
    number of rows. Returns one string per terminal row."""
    lines = []
    for top_row, bottom_row in zip(px[0::2], px[1::2]):
        out = []
        for top, bottom in zip(top_row, bottom_row):
            if top is None and bottom is None:
                out.append(RESET + " ")  # background shows
            elif bottom is None:
                out.append(RESET + fg(top) + UPPER)
            elif top is None:
                out.append(RESET + fg(bottom) + LOWER)
            else:
                out.append(fg(top) + bg(bottom) + UPPER)
        lines.append("".join(out) + RESET)
    return lines

ART = [".RR.RR.", "RRWRRRR", "RRRRRRR",
       ".RRRRR.", "..RRR..", "...R..."]
PAL = {"R": (220, 60, 80), "W": (255, 230, 235)}
pixels = [[PAL.get(ch) for ch in row] for row in ART]
print("\n".join(render(pixels)))
```

Kitty graphics through tmux: one terminal row of a sprite as one image, shown with Unicode placeholders.

```python
import base64, fcntl, os, struct, sys, termios, zlib

IN_TMUX = bool(os.environ.get("TMUX"))
PLACEHOLDER = "\U0010EEEE"
# Row/column numbers: kitty's rowcolumn-diacritics.txt.
# Limits: 24 entries = at most 24 columns per image (a desk
# at 1x is 22); ids go in a 256-colour foreground, so < 256.
DIACRITICS = [chr(c) for c in (
    0x0305, 0x030D, 0x030E, 0x0310, 0x0312, 0x033D, 0x033E,
    0x033F, 0x0346, 0x034A, 0x034B, 0x034C, 0x0350, 0x0351,
    0x0352, 0x0357, 0x035B, 0x0363, 0x0364, 0x0365, 0x0366,
    0x0367, 0x0368, 0x0369)]

def cell_size():
    """Cell size in pixels, from TIOCGWINSZ on stdout."""
    try:
        raw = fcntl.ioctl(sys.stdout.fileno(),
                          termios.TIOCGWINSZ, b"\0" * 8)
        rows, cols, xpix, ypix = struct.unpack("HHHH", raw)
    except (OSError, ValueError):
        rows = cols = xpix = ypix = 0
    if not (rows and cols and xpix and ypix):
        return 10, 20  # unknown: a guess, so say so
    return xpix // cols, ypix // rows

def apc(ctrl, payload=""):
    seq = "\x1b_G" + ctrl + (";" + payload if payload else "")
    seq += "\x1b\\"
    if IN_TMUX:  # DCS passthrough; double every ESC inside
        seq = "\x1bPtmux;" + seq.replace("\x1b", "\x1b\x1b")
        seq += "\x1b\\"
    return seq

def upload_row(img_id, rgba, w, h, cols):
    """One terminal row: w x h RGBA pixels, pre-scaled."""
    out = [apc(f"a=d,d=I,i={img_id},q=2")]  # delete first
    data = base64.b64encode(zlib.compress(rgba)).decode()
    chunks = [data[i:i + 4096]
              for i in range(0, len(data), 4096)]
    head = (f"a=T,U=1,i={img_id},f=32,s={w},v={h},c={cols},"
            "r=1,C=1,q=2,o=z,")
    for k, chunk in enumerate(chunks):
        m = 1 if k < len(chunks) - 1 else 0
        ctrl = (head + f"m={m}") if k == 0 else f"m={m},q=2"
        out.append(apc(ctrl, chunk))
    return "".join(out)

def placeholder_row(img_id, cols):
    """Text that shows the image; id = foreground colour."""
    row0 = DIACRITICS[0]  # one-row image: always row 0
    cells = "".join(PLACEHOLDER + row0 + DIACRITICS[c]
                    for c in range(cols))
    return f"\x1b[0m\x1b[38;5;{img_id}m{cells}\x1b[0m"
```

Per frame: `cw, ch = cell_size()` and `p = max(1, round(zoom * ch / 2))`; for each row that changed, pre-scale it (see Zoom), write `upload_row(id, rgba, cols * cw, ch, cols)` first, then `placeholder_row(id, cols)` where the row belongs. Re-send all rows a few frames after start. The working version alternated two ids per row (see Findings), so the delete never hit the image on screen. `q=2` suppresses the terminal's replies; `C=1` keeps the cursor where it is.

### Open

- Ghostty's column inference (column = position in a run of placeholders when the diacritic is missing) wasn't tested on its own; the probe suggests it works.
- Reattach: images live in the terminal, not in tmux, so a newly attached Ghostty window presumably starts without them and shows blank rows until everything is re-sent (not tested). How the app would notice a new client is open.
- Whether `on` still loses uploads with the final version was never measured (the 13 of 193 recording predates the delete fix). If it does, a row that doesn't change would stay stale until it changes (expected, not observed).
- Redrawing only changed lines instead of rewriting the whole screen at 8 fps might stop the losses under `on`. Untested.
- The mechanisms behind root causes 1 and 3 are best explanations, not verified (in tmux's source and in Ghostty respectively).
- Whether any of the libraries above handles tmux redraws, diacritic stripping or stale placements: untested.
- Other terminals and other tmux versions: untested.

#!/usr/bin/env bash
# Test runner for the site. Usage: tests/test-site.sh [test_name ...]
set -u
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
FAILS=0
WORK="$(mktemp -d)"

trap 'rm -rf "$WORK"' EXIT

# Copy the work tree (without .git, _site, caches, process scratch) to a temp dir; print its path.
make_copy() {
  local d
  d="$(mktemp -d "$WORK/copy.XXXXXX")"
  tar -C "$ROOT" --exclude=./.git --exclude=./_site --exclude=./.jekyll-cache \
      --exclude=./.superpowers -cf - . | tar -C "$d" -xf -
  echo "$d"
}

# empty_posts: remove the committed note from $COPY, for tests that count notes.
empty_posts() { rm -f "$COPY"/_posts/*; }

fail() { echo "  FAIL: $*"; FAILS=$((FAILS + 1)); }
assert_status() { # expected actual label
  [ "$1" = "$2" ] || fail "$3: expected exit $1, got $2"
}
assert_file() { [ -e "$1" ] || fail "missing: ${1#"$COPY"/}"; }
assert_no_file() { [ ! -e "$1" ] || fail "should not exist: ${1#"$COPY"/}"; }
assert_same() { cmp -s "$1" "$2" || fail "differs: $1 vs $2"; }
assert_contains() { # text haystack label
  printf '%s' "$2" | grep -q -- "$1" || fail "${3:-output} lacks '$1'"
}

build_copy() { COPY="$(make_copy)"; (cd "$COPY" && ./site.sh build >"$COPY/build.log" 2>&1); BUILD_STATUS=$?; }

test_build_succeeds() {
  build_copy
  assert_status 0 "$BUILD_STATUS" "build"
  assert_file "$COPY/_site/index.html"
  assert_file "$COPY/_site/imprint.html"
}

test_build_from_subdir() {
  COPY="$(make_copy)"
  (cd "$COPY/fonts" && ../site.sh build >"$COPY/build.log" 2>&1)
  assert_status 0 "$?" "build from subdir"
  assert_file "$COPY/_site/index.html"
  assert_no_file "$COPY/fonts/_site"
}

# check_after <file> <text>: append text to a built file and run the checks; sets OUT and STATUS.
check_after() {
  printf '%s\n' "$2" >>"$COPY/_site/$1"
  OUT="$(cd "$COPY" && bash tests/check-site.sh _site 2>&1)"; STATUS=$?
}

test_check_flags_broken_pages() {
  build_copy
  assert_status 0 "$BUILD_STATUS" "build"
  cp -r "$COPY/_site" "$COPY/good"
  local html want
  while IFS='|' read -r want html; do
    rm -rf "$COPY/_site"; cp -r "$COPY/good" "$COPY/_site"
    check_after notizen/index.html "$html"
    assert_status 1 "$STATUS" "check-site with $html"
    assert_contains "notizen/index.html: $want" "$OUT" "check-site output"
  done <<'CASES'
broken link|<a href="/nowhere">x</a>
missing anchor|<a href="/#nowhere">x</a>
missing anchor|<a href="#nowhere">x</a>
contains a script|<script src="/x.js"></script>
contains an embed|<iframe title="x"></iframe>
loads a file from another host|<img alt="" src="https://example.org/x.png">
loads a file from another host|<link rel="stylesheet" href="//example.org/x.css">
contains an open placeholder|<p>TODO</p>
must have exactly one h1|<h1>Second</h1>
CASES
}

test_check_flags_missing_page() {
  build_copy
  rm "$COPY/_site/imprint.html"
  OUT="$(cd "$COPY" && bash tests/check-site.sh _site 2>&1)"; STATUS=$?
  assert_status 1 "$STATUS" "check-site"
  assert_contains "imprint.html: missing" "$OUT" "check-site output"
}

test_languages_are_linked() {
  build_copy
  local pair de en base=https://www.michael-ostner.consulting f
  for pair in "/ /en/" "/notizen/ /notes/"; do
    read -r de en <<<"$pair"
    grep -q '<html lang="de">' "$COPY/_site${de}index.html" || fail "$de is not marked as German"
    grep -q '<html lang="en">' "$COPY/_site${en}index.html" || fail "$en is not marked as English"
    for f in "$de" "$en"; do
      grep -qF "hreflang=\"de\" href=\"$base$de\"" "$COPY/_site${f}index.html" || fail "$f lacks the German alternate"
      grep -qF "hreflang=\"en\" href=\"$base$en\"" "$COPY/_site${f}index.html" || fail "$f lacks the English alternate"
    done
  done
  grep -qF "<link rel=\"canonical\" href=\"$base/imprint\"" "$COPY/_site/imprint.html" || fail "imprint canonical changed"
}

test_excluded_files_absent() {
  build_copy
  local f
  assert_file "$COPY/_site/index.html"
  for f in docs README.md README.html LICENSE.md LICENSE.html CLAUDE.md site.sh \
           Gemfile Gemfile.lock tests _templates CNAME; do
    assert_no_file "$COPY/_site/$f"
  done
}

test_check_flags_leaked_file() {
  build_copy
  touch "$COPY/_site/site.sh"
  local out status
  out="$(cd "$COPY" && bash tests/check-site.sh _site 2>&1)"; status=$?
  assert_status 1 "$status" "check-site"
  assert_contains "site.sh" "$out" "check-site output"
}

# new_note <title>: run `./site.sh new` in $COPY; sets NEW_OUT and NEW_STATUS.
new_note() { NEW_OUT="$(cd "$COPY" && ./site.sh new "$1" 2>&1)"; NEW_STATUS=$?; }

test_new_creates_note() {
  COPY="$(make_copy)"
  new_note "Kitty: tmux & Ghostty's \"quirks\" / 2"
  local rel="_posts/$(TZ=Europe/Berlin date +%F)-kitty-tmux-ghosttys-quirks-2.md"
  assert_status 0 "$NEW_STATUS" "new"
  [ "$NEW_OUT" = "$rel" ] || fail "new printed '$NEW_OUT', expected '$rel'"
  sed -i 's/^summary: .*/summary: "A summary"/' "$COPY/$rel"
  (cd "$COPY" && ./site.sh build >"$COPY/build.log" 2>&1); assert_status 0 "$?" "build"
  local page="$COPY/_site/notes/kitty-tmux-ghosttys-quirks-2/index.html"
  assert_file "$page"
  grep -qF '<h1>Kitty: tmux &amp; Ghostty&#39;s &quot;quirks&quot; / 2</h1>' "$page" 2>/dev/null \
    || fail "h1 not escaped as expected"
  local h
  while IFS= read -r h; do
    grep -qxF -- "$h" "$COPY/$rel" || fail "note lacks heading '$h'"
  done < <(grep -E '^##+ ' "$COPY/_templates/note.md")
}

test_new_takes_unquoted_words() {
  COPY="$(make_copy)"
  NEW_OUT="$(cd "$COPY" && ./site.sh new My title words 2>&1)"; NEW_STATUS=$?
  assert_status 0 "$NEW_STATUS" "new"
  [ "$NEW_OUT" = "_posts/$(TZ=Europe/Berlin date +%F)-my-title-words.md" ] || fail "slug wrong: $NEW_OUT"
  grep -qxF 'title: "My title words"' "$COPY/$NEW_OUT" || fail "title not complete"
}

test_new_umlauts() {
  COPY="$(make_copy)"
  new_note "Größe über Maß"
  assert_status 0 "$NEW_STATUS" "new"
  [ "$NEW_OUT" = "_posts/$(TZ=Europe/Berlin date +%F)-groesse-ueber-mass.md" ] || fail "slug wrong: $NEW_OUT"
}

test_new_refuses_existing() {
  COPY="$(make_copy)"
  new_note "Twice"
  assert_status 0 "$NEW_STATUS" "first new"
  local sum; sum="$(cksum <"$COPY/$NEW_OUT")"
  new_note "Twice"
  assert_status 1 "$NEW_STATUS" "second new"
  assert_contains "exists" "$NEW_OUT" "second new output"
  [ "$sum" = "$(cksum <"$COPY/_posts/$(TZ=Europe/Berlin date +%F)-twice.md")" ] || fail "existing note was modified"
}

test_new_refuses_empty_slug() {
  COPY="$(make_copy)"
  empty_posts
  new_note "!!!"
  assert_status 1 "$NEW_STATUS" "new '!!!'"
  new_note ""
  assert_status 1 "$NEW_STATUS" "new ''"
  [ -z "$(ls "$COPY/_posts" 2>/dev/null)" ] || fail "a file was created"
}

# note_build <title> [sed-script-for-the-note]: new note in a fresh copy, optionally edit it, build.
note_build() {
  COPY="$(make_copy)"
  new_note "$1"
  NOTE="$COPY/$NEW_OUT"
  sed -i 's/^summary: .*/summary: "A summary"/' "$NOTE"
  [ -z "${2:-}" ] || sed -i "$2" "$NOTE"
  (cd "$COPY" && ./site.sh build >"$COPY/build.log" 2>&1); BUILD_STATUS=$?
}

test_note_page_builds() {
  note_build "Test note"
  assert_status 0 "$BUILD_STATUS" "build"
  local page="$COPY/_site/notes/test-note/index.html" html
  assert_file "$page"
  html="$(cat "$page" 2>/dev/null)"
  assert_contains "Test note" "$html" "page"
  assert_contains "<title>Test note | Notes | Michael Ostner Consulting GmbH</title>" "$html" "page"
  assert_contains "Pick up from here" "$html" "page"
  assert_contains "Written with AI." "$html" "page"
  assert_contains '<link rel="canonical" href="https://www.michael-ostner.consulting/notes/test-note/"' "$html" "page"
}

test_check_rejects_missing_heading() {
  note_build "Test note" '/^### Dead ends$/d'
  assert_status 1 "$BUILD_STATUS" "build"
  assert_contains "Dead ends" "$(cat "$COPY/build.log")" "build log"
  assert_contains "test-note.md" "$(cat "$COPY/build.log")" "build log"
}

test_check_rejects_reordered_heading() {
  note_build "Test note" '/^### Code$/{s/Code/Open/;b};/^### Open$/s/Open/Code/'
  assert_status 1 "$BUILD_STATUS" "build"
  assert_contains "test-note.md" "$(cat "$COPY/build.log")" "build log"
}

test_check_ignores_headings_in_code_fences() {
  note_build "Test note" '/^## Pick up from here$/i\
```markdown\
## not a heading\
```\
'
  assert_status 0 "$BUILD_STATUS" "build"
}

test_check_rejects_host_details() {
  local bad
  for bad in "/home/x/y" "/Users/x" "$(whoami)" "$(hostname)"; do
    note_build "Test note" "\$a\\
see $bad here"
    assert_status 1 "$BUILD_STATUS" "build with '$bad'"
    assert_contains "test-note.md" "$(cat "$COPY/build.log")" "build log for '$bad'"
  done
  note_build "Test note" '$a\
Written by Michael'
  assert_status 0 "$BUILD_STATUS" "build with 'Michael'"
}

test_check_rejects_liquid_outside_raw() {
  note_build "Test note" '$a\
Use {{ name }} here'
  assert_status 1 "$BUILD_STATUS" "build with {{ outside raw"
  assert_contains "test-note.md" "$(cat "$COPY/build.log")" "build log"
  note_build "Test note" '$a\
{% raw %}\
Use {{ name }} and {% if x %} here\
{% endraw %}'
  assert_status 0 "$BUILD_STATUS" "build with {{ inside raw"
  assert_contains "Use {{ name }} and {% if x %} here" "$(cat "$COPY/_site/notes/test-note/index.html")" "page"
}

test_check_rejects_empty_summary() {
  note_build "Test note" 's/^summary: .*/summary: ""/'
  assert_status 1 "$BUILD_STATUS" "build with empty summary"
  assert_contains "test-note.md" "$(cat "$COPY/build.log")" "build log"
  note_build "Test note" '/^summary: /d'
  assert_status 1 "$BUILD_STATUS" "build without summary"
  note_build "Test note" 's/^summary: .*/summary: ""/;/^tags: \[\]$/a\
published: false'
  assert_status 0 "$BUILD_STATUS" "unpublished note may have an empty summary"
}

test_check_ignores_common_word_host_names() {
  CHECK_USER=root CHECK_HOST=localhost note_build "Test note" '$a\
Root cause: localhost is not a host name'
  assert_status 0 "$BUILD_STATUS" "build under a common-word user name"
  CHECK_USER=zebrafish CHECK_HOST=zebrabox note_build "Test note" '$a\
see zebrafish here'
  assert_status 1 "$BUILD_STATUS" "build with an uncommon user name"
  CHECK_USER=zebrafish CHECK_HOST=zebrabox note_build "Test note" '$a\
see zebrabox here'
  assert_status 1 "$BUILD_STATUS" "build with an uncommon host name"
}

test_unpublished_excluded() {
  note_build "Test note" '/^tags: \[\]$/a\
published: false'
  assert_status 0 "$BUILD_STATUS" "build"
  assert_no_file "$COPY/_site/notes/test-note"
}

# nav_texts <html file>: the link texts of the main navigation, one per line.
nav_texts() { sed -n '/<nav class="site-nav"/,/<\/nav>/p' "$1" | sed -n 's/.*<a [^>]*>\([^<]*\)<\/a>.*/\1/p'; }

test_index_lists_notes() {
  COPY="$(make_copy)"
  new_note "First note"
  local first="$COPY/_posts/$(TZ=Europe/Berlin date -d yesterday +%F)-first-note.md"
  mv "$COPY/$NEW_OUT" "$first"
  new_note "Second note"; local second="$COPY/$NEW_OUT"
  sed -i "s/^date: .*/date: $(TZ=Europe/Berlin date -d yesterday +%F)/; s/^summary: .*/summary: \"First summary\"/" "$first"
  sed -i 's/^summary: .*/summary: "Second summary"/' "$second"
  (cd "$COPY" && ./site.sh build >"$COPY/build.log" 2>&1) ; assert_status 0 "$?" "build"
  local idx="$COPY/_site/notes/index.html" html a b
  assert_file "$idx"
  html="$(cat "$idx" 2>/dev/null)"
  a="$(grep -bo '/notes/second-note/' <<<"$html" | head -1 | cut -d: -f1)"
  b="$(grep -bo '/notes/first-note/' <<<"$html" | head -1 | cut -d: -f1)"
  { [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]; } || fail "second note not listed before first note"
  assert_contains "First summary" "$html" "index"
  assert_contains "Second summary" "$html" "index"
}

test_nav_order() {
  note_build "Test note"
  assert_status 0 "$BUILD_STATUS" "build"
  local de="Leistungen Über mich Notizen Kontakt English" en="Services About Notes Contact Deutsch" f
  for f in index.html imprint.html datenschutz.html notizen/index.html; do
    [ "$(nav_texts "$COPY/_site/$f" | paste -sd' ')" = "$de" ] || fail "nav of $f is not as expected"
  done
  for f in en/index.html notes/index.html notes/test-note/index.html; do
    [ "$(nav_texts "$COPY/_site/$f" | paste -sd' ')" = "$en" ] || fail "nav of $f is not as expected"
  done
  grep -q '<a class="lang" href="/notizen/"' "$COPY/_site/notes/test-note/index.html" || fail "a note does not link to the German index"
  ! grep -rqF "Lab notes" --include='*.html' "$COPY/_site" || fail "a built page still contains 'Lab notes'"
  [ "$(grep -o '<title>[^<]*</title>' "$COPY/_site/notes/index.html")" = "<title>Notes | Michael Ostner Consulting GmbH</title>" ] || fail "notes index title is not as expected"
}

test_sitemap_and_feed() {
  COPY="$(make_copy)"
  empty_posts
  new_note "Visible note"
  sed -i 's/^summary: .*/summary: "A summary"/' "$COPY/$NEW_OUT"
  new_note "Hidden note"
  sed -i '/^tags: \[\]$/a\
published: false' "$COPY/$NEW_OUT"
  (cd "$COPY" && ./site.sh build >"$COPY/build.log" 2>&1); assert_status 0 "$?" "build"
  local map feed base=https://www.michael-ostner.consulting
  map="$(cat "$COPY/_site/sitemap.xml" 2>/dev/null)"; feed="$(cat "$COPY/_site/feed.xml" 2>/dev/null)"
  [ "$(grep -c '<url>' <<<"$map")" = 7 ] || fail "sitemap should have 7 <url> entries"
  ! command -v xmllint >/dev/null || xmllint --noout "$COPY/_site/sitemap.xml" || fail "sitemap not well-formed"
  assert_contains "<loc>$base/</loc>" "$map" "sitemap"
  assert_contains "<loc>$base/imprint</loc>" "$map" "sitemap"
  assert_contains "<loc>$base/notes/</loc>" "$map" "sitemap"
  assert_contains "<loc>$base/en/</loc>" "$map" "sitemap"
  assert_contains "<loc>$base/datenschutz</loc>" "$map" "sitemap"
  assert_contains "$base/notes/visible-note/" "$map" "sitemap"
  assert_contains "$base/notes/visible-note/" "$feed" "feed"
  ! grep -q "hidden-note" <<<"$map" || fail "unpublished note in sitemap"
  ! grep -q "hidden-note" <<<"$feed" || fail "unpublished note in feed"
}

if [ $# -gt 0 ]; then TESTS=("$@"); else
  mapfile -t TESTS < <(declare -F | awk '{print $3}' | grep '^test_')
fi
for t in "${TESTS[@]}"; do
  echo "== $t"
  before=$FAILS
  "$t"
  [ "$FAILS" = "$before" ] && echo "  PASS"
done
if [ "$FAILS" -gt 0 ]; then echo "$FAILS failure(s)"; exit 1; fi
echo "all passed"

#!/usr/bin/env bash
# Checks a built site. Usage: tests/check-site.sh <site_dir>
# Prints "check-site: <file>: <problem>" per failure; exits 1 if any.
set -u
SITE="${1:?usage: check-site.sh <site_dir>}"
SRC="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
bad=0
problem() { echo "check-site: $1: $2"; bad=1; }

for f in docs README.md README.html LICENSE.md LICENSE.html CLAUDE.md site.sh \
         Gemfile Gemfile.lock tests _templates; do
  [ ! -e "$SITE/$f" ] || problem "$f" "must not be published"
done

for f in index.html imprint.html style.css; do
  if [ ! -e "$SITE/$f" ]; then problem "$f" "missing"
  elif ! cmp -s "$SITE/$f" "$SRC/$f"; then problem "$f" "differs from source"
  fi
done

# Notes: heading skeleton and no host details, for every post (published or not).
# Headings inside fenced code blocks (``` or ~~~) are ignored.
headings() {
  awk '/^(```|~~~)/ { fence = !fence; next } !fence && /^##+ / { print }' "$1"
}
tail_from_pickup() { sed -n '/^## Pick up from here$/,$p'; }
expected="$(headings "$SRC/_templates/note.md" | tail_from_pickup)"
# User and host name of this machine, unless they are common words or very short
# (a note about a "root cause" must not fail under root). CHECK_USER/CHECK_HOST are for tests.
host_user="${CHECK_USER-$(whoami)}"; host_name="${CHECK_HOST-$(hostname)}"
for v in host_user host_name; do
  case "${!v,,}" in
    root|user|admin|runner|localhost|ubuntu|debian|builder|build|docker|github|home|test|ci) printf -v "$v" '' ;;
  esac
  [ "$(printf '%s' "${!v}" | wc -m)" -ge 4 ] || printf -v "$v" ''
done
shopt -s nullglob
for post in "$SRC"/_posts/*.md; do
  name="_posts/$(basename "$post")"
  actual="$(headings "$post" | tail_from_pickup)"
  if [ "$actual" != "$expected" ]; then
    reported=0
    while IFS= read -r h; do
      if ! printf '%s\n' "$actual" | grep -qxF -- "$h"; then
        problem "$name" "missing heading '$h'"; reported=1
      fi
    done <<<"$expected"
    [ $reported = 1 ] || problem "$name" "headings from '## Pick up from here' on must match the template, in order, with nothing added"
  fi
  # {{ or {% outside {% raw %}...{% endraw %} would be eaten by Liquid.
  if awk '/\{% *raw *%\}/ { raw = 1 } !raw && /\{\{|\{%/ { found = 1 } /\{% *endraw *%\}/ { raw = 0 } END { exit !found }' "$post"; then
    problem "$name" "contains '{{' or '{%' outside {% raw %}...{% endraw %}"
  fi
  fm="$(awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f' "$post")"
  if ! grep -qE '^published:[[:space:]]*false' <<<"$fm" \
     && ! grep -qE '^summary:[[:space:]]*[^[:space:]"'"'"']' <<<"$fm" \
     && ! grep -qE '^summary:[[:space:]]*(".*[^"[:space:]].*"|'"'"'.*[^'"'"'[:space:]].*'"'"')' <<<"$fm"; then
    problem "$name" "summary is empty or missing"
  fi
  for pat in '/home/' '/Users/'; do
    ! grep -qiF -- "$pat" "$post" || problem "$name" "contains host detail '$pat'"
  done
  for pat in "$host_user" "$host_name"; do
    [ -z "$pat" ] || ! grep -qiwF -- "$pat" "$post" || problem "$name" "contains host detail (user or host name of this machine)"
  done
done

# Every published, non-future post is on the index, in the sitemap and in the feed.
for post in "$SRC"/_posts/*.md; do
  base="$(basename "$post" .md)"; slug="${base#????-??-??-}"; name="_posts/$(basename "$post")"
  fm="$(awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f' "$post")"
  grep -qE '^published:[[:space:]]*false' <<<"$fm" && continue
  pdate="$(sed -n 's/^date:[[:space:]]*\([0-9-]*\).*/\1/p' <<<"$fm" | head -1)"
  [ -z "$pdate" ] || [ "$pdate" \> "$(TZ=Europe/Berlin date +%F)" ] && continue
  for f in notes/index.html sitemap.xml feed.xml; do
    grep -qF "/notes/$slug/" "$SITE/$f" 2>/dev/null || problem "$name" "/notes/$slug/ missing from $f"
  done
done

exit $bad

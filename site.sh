#!/usr/bin/env bash
# Entry point for the Notes site. Everything Ruby/Jekyll runs in a podman container.
set -u
cd "$(dirname "$(readlink -f "$0")")" || exit 1

IMAGE=docker.io/library/ruby:3.3.4

need_podman() {
  if ! command -v podman >/dev/null 2>&1; then
    echo "site.sh: podman not found" >&2
    exit 1
  fi
}

usage() {
  cat <<'USAGE'
Usage: ./site.sh <command>
  help     list the commands
  serve    preview at http://127.0.0.1:4000 with live reload, incl. unpublished and future-dated notes
  new <title words>  create _posts/<date>-<slug>.md from the note template and print its path
  build    one-off build like production; non-zero exit on errors (run before committing)
USAGE
}

# new_note <title>: create a note from _templates/note.md (host only: bash + sed)
new_note() {
  local title="${1:-}" slug esc date path line
  slug="$(printf '%s' "$title" \
    | sed -e 's/ä/ae/g; s/ö/oe/g; s/ü/ue/g; s/Ä/ae/g; s/Ö/oe/g; s/Ü/ue/g; s/ß/ss/g' \
    | tr 'A-Z' 'a-z' | tr -d "'\"" | sed -e 's/[^a-z0-9][^a-z0-9]*/-/g; s/^-//; s/-$//')"
  if [ -z "$slug" ]; then
    echo "site.sh: cannot make a slug from '$title'" >&2
    return 1
  fi
  for path in _posts/????-??-??-"$slug".md; do
    if [ -e "$path" ]; then echo "$path exists" >&2; return 1; fi
  done
  esc="$(printf '%s' "$title" | sed -e 's/\\/\\\\/g; s/"/\\"/g')"
  date="$(TZ=Europe/Berlin date +%F)"
  path="_posts/$date-$slug.md"
  mkdir -p _posts
  while IFS= read -r line; do
    if [[ $line == *__TITLE__* ]]; then line="${line%%__TITLE__*}$esc${line#*__TITLE__}"; fi
    if [[ $line == *__DATE__* ]]; then line="${line%%__DATE__*}$date${line#*__DATE__}"; fi
    printf '%s\n' "$line"
  done <_templates/note.md >"$path"
  echo "$path"
}

# in_container [podman args...] -- <cmd...>
in_container() {
  local pargs=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do pargs+=("$1"); shift; done
  shift
  local tty=()
  [ -t 0 ] && tty=(-it)
  podman run --rm "${tty[@]}" "${pargs[@]}" \
    -v "$PWD:/srv/site:z" -w /srv/site \
    -v lab-notes-gems:/usr/local/bundle:z \
    "$IMAGE" \
    bash -c '(bundle check >/dev/null 2>&1 || bundle install) && "$@"' bash "$@"
}

case "${1:-help}" in
  help) usage ;;
  new) new_note "${*:2}" || exit 1 ;;
  build)
    need_podman
    in_container -- env JEKYLL_ENV=production bundle exec jekyll build || exit $?
    bash tests/check-site.sh _site
    ;;
  serve)
    need_podman
    echo "http://127.0.0.1:4000/notes/"
    in_container --name lab-notes-serve --replace \
      -p 127.0.0.1:4000:4000 -p 127.0.0.1:35729:35729 -- \
      bundle exec jekyll serve --host 0.0.0.0 --livereload --unpublished --future
    ;;
  *) usage >&2; exit 1 ;;
esac

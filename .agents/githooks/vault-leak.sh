#!/usr/bin/env bash
# usage: sourced by public-repo.sh, pre-push, git-task and command-policy.sh (not a git hook itself).
# what: in a public repository whose board is a private Obsidian vault (board.md provider: obsidian), keeps vault paths
# and note text out of commits, branch names and pull request text.
# verify: .agents/tests/test_vault_leak.sh

vault_leak_provider() { # repo-root -> 0 when the board is an Obsidian vault
  [ "$(sed -n 's/^provider:[[:space:]]*\([A-Za-z0-9_-]*\).*/\1/p' "$1/.agents/board.md" 2>/dev/null | head -n 1)" = obsidian ]
}

# The first of these that exists: what the repository already publishes.
vault_leak_base() { # repo-root
  local r
  for r in origin/HEAD origin/main origin/master main master HEAD; do
    git -C "$1" rev-parse -q --verify "$r^{commit}" >/dev/null 2>&1 && { echo "$r"; return; }
  done
}

# Same normalisation for notes, for what is about to be published and for what is already tracked.
VAULT_LEAK_NORM='
function norm(s) {
  gsub(/\r/, "", s); gsub(/\\[nrt]/, " ", s)
  sub(/^[ \t]+/, "", s)
  while (sub(/^(>|#+|\/\/+|--+|<!--|[-*+]|[0-9]+[.)]|\[[ xX\/-]\])[ \t]*/, "", s)) ;
  gsub(/\*|`|~~|_|\[\[|\]\]/, "", s)
  gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s)
  return tolower(s)
}
function slug(s) { s = tolower(s); gsub(/[^a-z0-9]+/, "-", s); sub(/^-/, "", s); sub(/-$/, "", s); return s }'

# The vault path in every form someone may write it, one per line. Also sets VL_SLUGS (the full paths, as in a branch name).
vault_leak_paths() { # vault-path...
  local v p h hp list='' slugs=''
  hp=$(cd "$HOME" 2>/dev/null && pwd -P)
  for v in "$@"; do
    while [ "${v%/}" != "$v" ]; do v=${v%/}; done
    case "$v" in
      '~/'*) list="$list$v"$'\n'; p="$HOME/${v#??}" ;;
      /*) p=$v ;;
      *) continue ;;
    esac
    for p in "$p" "$(cd "$p" 2>/dev/null && pwd -P)"; do
      [ -n "$p" ] && [ "$p" != "$HOME" ] && [ "$p" != "$hp" ] || continue
      list="$list$p"$'\n'; slugs="$slugs$p"$'\n'
      for h in "$HOME" "$hp"; do
        [ -n "$h" ] || continue
        case "$p" in "$h"/*) list="$list~/${p#"$h"/}"$'\n'"\$HOME/${p#"$h"/}"$'\n'"\${HOME}/${p#"$h"/}"$'\n' ;; esac
      done
    done
  done
  VL_PATHS=$list; VL_SLUGS=$slugs
}

# stdin: "<where>\t<text>" lines, where "branch name" marks a branch. Nothing is printed and 0 returned when clean;
# else what and where goes to stderr and the result is 1. Call only when vault_leak_provider says yes.
vault_leak() { # repo-root message-prefix "base revs"
  local root=$1 who=$2 bases=$3 tmp rc
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/vault-leak.XXXXXX") || { echo "$who: could not check for vault text (no temp folder)" >&2; return 1; }
  vault_leak_run "$root" "$who" "$bases" "$tmp"; rc=$?
  rm -rf "$tmp"
  return $rc
}

vault_leak_run() { # repo-root prefix bases tmp-dir
  local root=$1 who=$2 bases=$3 tmp=$4 project set where status vault folder='' r revs='' found bad=0
  cat > "$tmp/text" || { echo "$who: could not check for vault text" >&2; return 1; }
  project=$(sed -n 's/^project:[[:space:]]*//p' "$root/.agents/board.md" | head -n 1 | sed -e 's/[[:space:]][[:space:]]*#.*$//' -e 's/[[:space:]]*$//' -e 's/^"\(.*\)"$/\1/')
  case "$project" in '<'*) project='' ;; esac
  set=${HARNESS_VAULT:-$(git -C "$root" config --get harness.vault 2>/dev/null)}

  # Where the notes are: asked of the board script.
  where=$(cd "$root" && HARNESS_ROOT="$root" .agents/bin/board where 2>/dev/null)
  status=$(printf '%s\n' "$where" | tail -n 1)
  vault=''
  if [ "${status#STATUS: OK}" != "$status" ]; then
    vault=$(printf '%s\n' "$where" | sed -n 1p); folder=$(printf '%s\n' "$where" | sed -n 2p)
    case "$folder" in /*) ;; *) [ -d "$vault/$folder" ] && folder="$vault/$folder" || folder="$vault/AI/Projects/$folder" ;; esac
  fi

  vault_leak_paths "$set" "$vault"
  VL_REF=''; [ -z "$project" ] || VL_REF="AI/Projects/$project/"
  found=$(VL_PATHS="$VL_PATHS" VL_SLUGS="$VL_SLUGS" VL_REF="$VL_REF" LC_ALL=C awk "$VAULT_LEAK_NORM"'
    function at(s, pat, front, back,   o, i, a, b) {
      o = 0
      while ((i = index(substr(s, o + 1), pat)) > 0) {
        i += o; a = i > 1 ? substr(s, i - 1, 1) : ""; b = substr(s, i + length(pat), 1)
        if ((!front || a !~ /[A-Za-z0-9]/) && (!back || b !~ /[A-Za-z0-9_-]/)) return 1
        o = i
      }
      return 0
    }
    BEGIN { n = split(ENVIRON["VL_PATHS"], P, "\n"); m = split(ENVIRON["VL_SLUGS"], S, "\n"); ref = ENVIRON["VL_REF"] }
    {
      t = index($0, "\t"); where = substr($0, 1, t - 1); s = substr($0, t + 1)
      gsub(/\\+\//, "/", s); gsub(/\\ /, " ", s)
      hit = 0
      for (i = 1; i <= n; i++) if (P[i] != "" && at(s, P[i], 0, 1)) hit = 1
      if (ref != "" && at(s, ref, 1, 0)) hit = 1
      # A real wikilink into the vault; "[[AI/...]]" and "<placeholders>" in generic text are not one.
      if (s ~ /\[\[AI\/[^]<.][^]<]*(\]\]|$)/) hit = 1
      if (where == "branch name") for (i = 1; i <= m; i++) if (S[i] != "" && index("-" slug(s) "-", "-" slug(S[i]) "-")) hit = 1
      if (hit && !seen[where]++) print where
    }' "$tmp/text") || { echo "$who: could not check for vault paths" >&2; return 1; }
  if [ -n "$found" ]; then
    echo "$who: path into the private Obsidian vault (public repo) in:" >&2
    printf '%s\n' "$found" | head -n 10 | sed 's/^/  /' >&2
    echo "  fix: remove the path or link; say what you mean in your own words" >&2
    bad=1
  fi

  if [ -z "$folder" ] || [ ! -d "$folder" ]; then
    echo "$who: warning: cannot reach the Obsidian vault, so note contents were not checked (see .agents/bin/board where)" >&2
    return $bad
  fi
  # One awk over all notes: each line and sentence long enough to be somebody's wording, as "<note file>\t<text>".
  find "$folder/" -type f -name '*.md' -exec env LC_ALL=C awk "$VAULT_LEAK_NORM"'
    function keep(c,   w) {
      sub(/[ .!?:;,]+$/, "", c); sub(/^ /, "", c)
      if (length(c) >= 40 && split(c, w, " ") >= 6 && !seen[c]++) print note "\t" c
    }
    FNR == 1 { note = FILENAME; sub(/.*\//, "", note); front = 0; if ($0 ~ /^---[ \t\r]*$/) { front = 1; next } }
    front { if ($0 ~ /^(---|\.\.\.)[ \t\r]*$/) front = 0; next }
    { line = norm($0); keep(line); n = split(line, part, /[.!?] |\|/); if (n > 1) for (i = 1; i <= n; i++) keep(part[i]) }
  ' {} + > "$tmp/chunks" || { echo "$who: could not read the notes in the vault" >&2; return 1; }
  [ -s "$tmp/chunks" ] || return $bad

  # What is to be published, joined per place, so a sentence wrapped over several lines is still found.
  LC_ALL=C awk "$VAULT_LEAK_NORM"'
    { t = index($0, "\t"); where = substr($0, 1, t - 1); s = norm(substr($0, t + 1))
      if (!(where in text)) { order[++n] = where; text[where] = "" }
      if (s != "") text[where] = text[where] == "" ? s : text[where] " " s }
    END { for (i = 1; i <= n; i++) print order[i] "\t" text[order[i]] }' "$tmp/text" > "$tmp/joined" || { echo "$who: could not check for vault text" >&2; return 1; }
  cut -f 2- "$tmp/chunks" > "$tmp/patterns"
  LC_ALL=C grep -F -f "$tmp/patterns" "$tmp/joined" > "$tmp/cand"; [ $? -le 1 ] || { echo "$who: could not check for vault text" >&2; return 1; }
  # Hits as "<note>\t<where>\t<chunk>"; a branch name is compared as a slug.
  LC_ALL=C awk -F '\t' "$VAULT_LEAK_NORM"'
    FILENAME == ARGV[1] { note[++n] = $1; chunk[n] = $2; next }
    FILENAME == ARGV[2] { for (i = 1; i <= n; i++) if (index($2, chunk[i])) print note[i] "\t" $1 "\t" chunk[i]; next }
    $1 == "branch name" { b = slug($2); for (i = 1; i <= n; i++) if (index(b, slug(chunk[i]))) print note[i] "\t" $1 "\t" chunk[i] }
  ' "$tmp/chunks" "$tmp/cand" "$tmp/text" > "$tmp/hits" || { echo "$who: could not check for vault text" >&2; return 1; }
  [ -s "$tmp/hits" ] || return $bad

  # Text the repository already tracks is not private (a README quoted in a note).
  for r in $bases; do git -C "$root" rev-parse -q --verify "$r^{commit}" >/dev/null 2>&1 && revs="$revs $r"; done
  : > "$tmp/base"
  if [ -n "$revs" ]; then
    git -C "$root" grep -I -h -e '' $revs -- > "$tmp/base" 2>/dev/null; [ $? -le 1 ] || { echo "$who: could not read the tracked files" >&2; return 1; }
  fi
  found=$(LC_ALL=C awk -F '\t' "$VAULT_LEAK_NORM"'
    FILENAME == ARGV[1] { hit[++n] = $0; chunk[n] = $3; if (length($3) > max) max = length($3); next }
    { s = norm($0); if (s == "") next
      buf = buf " " s
      for (i = 1; i <= n; i++) if (!old[i] && index(buf, chunk[i])) old[i] = 1
      if (length(buf) > max) buf = substr(buf, length(buf) - max + 1) }
    END { for (i = 1; i <= n; i++) if (!old[i]) { split(hit[i], h, "\t"); if (!seen[h[1] "\t" h[2]]++) print "  note \"" h[1] "\" in " h[2] } }
  ' "$tmp/hits" "$tmp/base") || { echo "$who: could not check for vault text" >&2; return 1; }
  if [ -n "$found" ]; then
    echo "$who: text from a private Obsidian vault note (public repo):" >&2
    printf '%s\n' "$found" | head -n 10 >&2
    echo "  fix: rewrite it in your own words; notes stay in the vault" >&2
    bad=1
  fi
  return $bad
}

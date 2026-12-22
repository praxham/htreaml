#!/usr/bin/env bash
set -euo pipefail

HTML_FILE="./index.html"
MEDIA_DIR="."

if [[ ! -f "$HTML_FILE" ]]; then
  echo "Error: HTML file not found: $HTML_FILE" >&2
  exit 1
fi

cp "$HTML_FILE" "${HTML_FILE}.bak"

js_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "$s"
}

shopt -s nocasematch

is_video() {
  [[ "$1" == *.mp4 || "$1" == *.mkv || "$1" == *.avi || "$1" == *.mov || "$1" == *.webm || "$1" == *.m4v ]]
}

insert_block() {
  INS="$2" NAME="$1" TARGET="${3:-}" awk '
    BEGIN {
      ins = ENVIRON["INS"]; target = ENVIRON["TARGET"]
      open_re = (target == "") ? "const[ \t]+" ENVIRON["NAME"] "[ \t]*=" : "episode_paths[ \t]*:"
    }
    target != "" && index($0, target) { seen = 1 }
    !done && (target == "" || seen) && $0 ~ open_re {
      p = index($0, "[]")
      if (p) {
        indent = $0; sub(/[^ \t].*/, "", indent)
        printf "%s[\n%s%s%s\n", substr($0, 1, p - 1), ins, indent, substr($0, p + 1)
        done = 1; next
      }
      inside = 1
    }
    inside && /^[ \t]*\],?[ \t\r]*$/ { printf "%s", ins; inside = 0; done = 1 }
    { print }
  ' "$HTML_FILE" > "${HTML_FILE}.tmp" && mv "${HTML_FILE}.tmp" "$HTML_FILE"
}

NEW_MOVIES=""
ADDED_MOVIES=0
declare -a SERIES_NAMES=()
declare -a SERIES_EP_LISTS=()

while IFS= read -r entry; do
  base="$(basename "$entry")"
  [[ "$base" == .* ]] && continue

  if [[ -f "$entry" ]] && is_video "$base"; then
    esc="$(js_escape "$base")"
    if ! grep -Fq "\"$esc\"" "$HTML_FILE"; then
      NEW_MOVIES+="      {
        path: \"$esc\",
        poster_image_file_url:
          \"\",
      },
"
      ((ADDED_MOVIES++)) || true
    fi
  elif [[ -d "$entry" ]]; then
    eps=()
    while IFS= read -r ep_file; do
      ep_base="$(basename "$ep_file")"
      if is_video "$ep_base"; then
        rel="${ep_file#./}"
        eps+=("$rel")
      fi
    done < <(find "$entry" -type f | sort)

    if [[ ${#eps[@]} -eq 1 ]]; then
      rel="${eps[0]}"
      esc="$(js_escape "$rel")"
      if ! grep -Fq "\"$esc\"" "$HTML_FILE"; then
        NEW_MOVIES+="      {
        path: \"$esc\",
        poster_image_file_url:
          \"\",
      },
"
        ((ADDED_MOVIES++)) || true
      fi
    elif [[ ${#eps[@]} -gt 1 ]]; then
      SERIES_NAMES+=("$base")
      joined="$(printf '%s\n' "${eps[@]}")"
      SERIES_EP_LISTS+=("$joined")
    fi
  fi
done < <(find "$MEDIA_DIR" -mindepth 1 -maxdepth 1 | sort)

if [[ -n "$NEW_MOVIES" ]]; then
  insert_block MOVIES "$NEW_MOVIES"
fi

NEW_SERIES=""
ADDED_SERIES=0
ADDED_EPISODES=0

for ((i = 0; i < ${#SERIES_NAMES[@]}; i++)); do
  sname="${SERIES_NAMES[$i]}"
  eps=()
  while IFS= read -r line; do eps+=("$line"); done <<<"${SERIES_EP_LISTS[$i]}"

  s_esc="$(js_escape "$sname")"

  if grep -Fq "path: \"$s_esc\"" "$HTML_FILE"; then
    NEW_EPS=""
    for rel in "${eps[@]}"; do
      ep_esc="$(js_escape "$rel")"
      if ! grep -Fq "\"$ep_esc\"" "$HTML_FILE"; then
        NEW_EPS+="          \"$ep_esc\",
"
        ((ADDED_EPISODES++)) || true
      fi
    done

    if [[ -n "$NEW_EPS" ]]; then
      insert_block SERIES "$NEW_EPS" "path: \"$s_esc\""
    fi
  else
    EP_BLOCK=""
    for rel in "${eps[@]}"; do
      ep_esc="$(js_escape "$rel")"
      EP_BLOCK+="          \"$ep_esc\",
"
      ((ADDED_EPISODES++)) || true
    done

    NEW_SERIES+="      {
        path: \"$s_esc\",
        poster_image_file_url:
          \"\",
        episode_paths: [
${EP_BLOCK}        ],
      },
"
    ((ADDED_SERIES++)) || true
  fi
done

if [[ -n "$NEW_SERIES" ]]; then
  insert_block SERIES "$NEW_SERIES"
fi

echo "Done! Added $ADDED_MOVIES movie(s), $ADDED_SERIES series, and $ADDED_EPISODES episode(s). Backup saved to ${HTML_FILE}.bak"
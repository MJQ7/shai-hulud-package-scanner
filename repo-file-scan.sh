#!/usr/bin/env bash
set -euo pipefail

VERBOSE=0

while getopts "v" opt; do
  case "$opt" in
    v) VERBOSE=1 ;;
    *) ;;
  esac
done
shift $((OPTIND - 1))

FILE_NAME="${1:?File Name Required}"
REPO_NAME="${2:?Repo Name(s) Required}"  
TOKEN="${3:?Bearer Token Required}"
REPO_OWNER="${4:-DEFRA}"

IFS="," read -ra REPOS <<< "$REPO_NAME"

for REPO in "${REPOS[@]}"; do
    REPO="${REPO//[[:space:]]/}"
    [ -n "$REPO" ] || continue

    URL="https://api.github.com/search/code?q=filename:$FILE_NAME+repo:$REPO_OWNER/$REPO"

    if [ "$VERBOSE" -eq 1 ]; then
        echo "DEBUG URL: $URL" >&2
    fi

    resp=$(curl -s "$URL" -H "Authorization: Bearer $TOKEN")

    if [ "$VERBOSE" -eq 1 ]; then
        echo "==== $REPO ====" >&2
        printf '%s\n' "$resp" | jq '.' >&2
        echo "==============" >&2
    fi
    
    if [ "$VERBOSE" -eq 0 ]; then
        count=$(printf '%s\n' "$resp" | jq '.total_count // 0')

        if [ "$count" = "0" ]; then
            printf '%-25s | %-7s | %s\n' "$REPO" "$count" "-"
        else
            while IFS= read -r path; do
                printf '%-25s | %-7s | %s\n' "$REPO" "$count" "$path"
            done < <(printf '%s\n' "$resp" | jq -r '.items[].path')
        fi
    fi
done
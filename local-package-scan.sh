#!/usr/bin/env bash
set -euo pipefail

GREEN='\033[0;32m'
BOLD_RED='\033[1;31m'
DEFAULT='\033[0m'

BASE_DIR="$HOME/repos"
CSV_URL="https://docs.google.com/spreadsheets/d/16aw6s7mWoGU7vxBciTEZSaR5HaohlBTfVirvI-PypJc/export?format=csv"
COMPROMISED_CSV="compromised-packages.csv"

echo "Downloading latest compromised package list..."
curl -sSL "$CSV_URL" -o "$COMPROMISED_CSV"

[ -n "$(tail -c1 "$COMPROMISED_CSV" 2>/dev/null)" ] && echo >> "$COMPROMISED_CSV"

echo "Finding lockfiles..."
mapfile -t LOCKFILES < <(find "$BASE_DIR" -type f -name 'package-lock.json')

if [ ${#LOCKFILES[@]} -eq 0 ]; then
  echo
  echo "No package-lock.json files found under $BASE_DIR"
  exit 0
else
  echo
  for lf in "${LOCKFILES[@]}"; do
    echo "  Found lockfile: $lf"
  done
fi

echo "Scanning lockfiles for compromised packages..."

printf '%-10s | %-60s | %-12s | %-8s | %s\n' \
  "STATUS" "PACKAGE" "VERSION" "LINE" "LOCATION"

vuln_count=0
pkg_count=0

while IFS=',' read -r pkg ver _; do

  pkg=$(echo "$pkg" | sed 's/^"\(.*\)"$/\1/' | tr -d '\r\n' | xargs)
  ver=$(echo "$ver" | sed 's/^"\(.*\)"$/\1/' | tr -d '\r\n' | xargs)

  ver=${ver#^}
  ver=${ver#~}

  [ -z "$pkg" ] && continue
  [ -z "$ver" ] && continue

  pkg_count=$((pkg_count + 1))
  found_any=false

  for lf in "${LOCKFILES[@]}"; do
    matches=$(grep -En "\"${pkg}\"[[:space:]]*:[[:space:]]*\"[~^]*${ver}\"" "$lf" || true)
    [ -z "$matches" ] && continue

    rel_path=${lf#"$BASE_DIR"/}
    found_any=true

    while IFS= read -r mline; do
      line_num=${mline%%:*}
      printf "${BOLD_RED}%-10s${DEFAULT} | %-60s | %-12s | %-8s | %s\n" \
        "VULNERABLE" \
        "$pkg" \
        "$ver" \
        "$line_num" \
        "$rel_path"
      vuln_count=$((vuln_count + 1))
    done <<< "$matches"
  done

  if [ "$found_any" = false ]; then
    printf "${GREEN}%-10s${DEFAULT} | %-60s | %-12s | %-8s | %s\n" \
      "SAFE" \
      "$pkg" \
      "$ver" \
      "-" \
      "-"
  fi
done < <(tail -n +2 "$COMPROMISED_CSV")
echo
echo "Scan complete."

lockfile_count=${#LOCKFILES[@]}
echo
echo "Summary:"
echo "  Lockfiles checked     : $lockfile_count"
echo "  Packages checked      : $pkg_count"
echo "  Vulnerabilities found : $vuln_count"

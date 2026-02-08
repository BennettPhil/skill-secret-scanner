#!/usr/bin/env bash
set -euo pipefail

# Secret Scanner - searches directories for accidentally committed secrets

FORMAT="text"
EXCLUDES=()
TARGET_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --format=*) FORMAT="${1#*=}"; shift ;;
    --exclude=*) EXCLUDES+=("${1#*=}"); shift ;;
    -*) echo "Error: unknown option $1" >&2; exit 2 ;;
    *) TARGET_DIR="$1"; shift ;;
  esac
done

TARGET_DIR="${TARGET_DIR:-.}"

if [ ! -d "$TARGET_DIR" ]; then
  echo "Error: directory '$TARGET_DIR' not found" >&2
  exit 2
fi

# Build grep exclude args
GREP_EXCLUDES=()
for pat in "${EXCLUDES[@]+"${EXCLUDES[@]}"}"; do
  GREP_EXCLUDES+=("--exclude-dir=$pat")
done

# Also exclude common binary/dependency dirs by default
GREP_EXCLUDES+=(--exclude-dir=.git --exclude-dir=node_modules --exclude-dir=__pycache__)
GREP_EXCLUDES+=(--binary-files=without-match)

# Secret patterns (pattern_name:regex)
declare -a PATTERNS=(
  "AWS access key:AKIA[0-9A-Z]\{16\}"
  "private key:-----BEGIN [A-Z ]*PRIVATE KEY-----"
  "password assignment:password[[:space:]]*[=:][[:space:]]*[\"'][^\"']\{4,\}"
  "api key assignment:api[_-]\{0,1\}key[[:space:]]*[=:][[:space:]]*[\"'][^\"']\{4,\}"
  "bearer token:bearer[[:space:]]\{1,\}[a-zA-Z0-9_\-\.]\{20,\}"
  "connection string:[a-z]\{3,\}://[^[:space:]:]\{1,\}:[^[:space:]@]\{1,\}@"
  "GitHub token:gh[pousr]_[A-Za-z0-9_]\{36,\}"
  "generic secret:secret[_-]\{0,1\}key[[:space:]]*[=:][[:space:]]*[\"'][^\"']\{4,\}"
)

FINDINGS=()

for entry in "${PATTERNS[@]}"; do
  PATTERN_NAME="${entry%%:*}"
  REGEX="${entry#*:}"
  
  MATCHES=$(grep -rnI "${GREP_EXCLUDES[@]}" -- "$REGEX" "$TARGET_DIR" 2>/dev/null || true)
  
  if [ -n "$MATCHES" ]; then
    while IFS= read -r line; do
      FILE=$(echo "$line" | cut -d: -f1)
      LINENO_VAL=$(echo "$line" | cut -d: -f2)
      CONTENT=$(echo "$line" | cut -d: -f3-)
      FINDINGS+=("$PATTERN_NAME|$FILE|$LINENO_VAL|$CONTENT")
    done <<< "$MATCHES"
  fi
done

if [ ${#FINDINGS[@]} -eq 0 ]; then
  if [ "$FORMAT" = "json" ]; then
    echo '{"findings":[],"count":0}'
  else
    echo "No secrets found in $TARGET_DIR"
  fi
  exit 0
fi

# Output findings
if [ "$FORMAT" = "json" ]; then
  python3 -c "
import json, sys
findings = []
for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    parts = line.split('|', 3)
    if len(parts) == 4:
        findings.append({
            'type': parts[0],
            'file': parts[1],
            'line': int(parts[2]) if parts[2].isdigit() else 0,
            'content': parts[3].strip()
        })
print(json.dumps({'findings': findings, 'count': len(findings)}, indent=2))
" <<EOF
$(printf '%s\n' "${FINDINGS[@]}")
EOF
else
  echo "Found ${#FINDINGS[@]} potential secret(s) in $TARGET_DIR:"
  echo ""
  for finding in "${FINDINGS[@]}"; do
    PATTERN_NAME="${finding%%|*}"
    REST="${finding#*|}"
    FILE="${REST%%|*}"
    REST2="${REST#*|}"
    LINENO_VAL="${REST2%%|*}"
    CONTENT="${REST2#*|}"
    echo "  [$PATTERN_NAME] $FILE:$LINENO_VAL"
    echo "    $CONTENT"
    echo ""
  done
fi

exit 1

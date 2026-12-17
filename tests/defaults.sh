#!/usr/bin/env bash
# Unit tests for lib/defaults.sh helpers.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/lib/defaults.sh"

PASS=0
FAIL=0

expect() {
  local name="$1" want="$2" got="$3"
  if [[ "$got" == "$want" ]]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    echo "FAIL: ${name}: want '${want}', got '${got}'" >&2
  fi
}

expect "localhost adds 127.0.0.1" \
  "http://localhost:8080,http://127.0.0.1:8080" \
  "$(olgene_default_allowed_origins http://localhost:8080)"
expect "127.0.0.1 adds localhost" \
  "http://127.0.0.1:9090,http://localhost:9090" \
  "$(olgene_default_allowed_origins http://127.0.0.1:9090)"
expect "https loopback without port" \
  "https://localhost,https://127.0.0.1" \
  "$(olgene_default_allowed_origins https://localhost)"
expect "trailing slash is dropped" \
  "http://localhost:8080,http://127.0.0.1:8080" \
  "$(olgene_default_allowed_origins http://localhost:8080/)"
expect "domain is unchanged" \
  "https://olgene.example.com" \
  "$(olgene_default_allowed_origins https://olgene.example.com)"
expect "localhost-prefixed domain is unchanged" \
  "http://localhost.example.com:8080" \
  "$(olgene_default_allowed_origins http://localhost.example.com:8080)"
expect "LAN IP is unchanged" \
  "http://192.168.1.100:8080" \
  "$(olgene_default_allowed_origins http://192.168.1.100:8080)"

echo "Passed: ${PASS}, Failed: ${FAIL}"
[[ "$FAIL" -eq 0 ]]

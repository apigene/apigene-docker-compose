#!/usr/bin/env bash
# Tests for scripts/publish-onprem-bundle.sh with a stub aws.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
failures=0
export CALLS="$WORK/calls" OL_GENE_RELEASES_BUCKET=b OL_GENE_RELEASES_URL_BASE=https://x
unset GITHUB_OUTPUT

mkdir -p "$WORK/bin" "$WORK/repo/scripts"
cp "$ROOT/scripts/publish-onprem-bundle.sh" "$WORK/repo/scripts/"
cat > "$WORK/bin/aws" <<'STUB_EOF'
#!/usr/bin/env bash
case "$1" in
  s3) echo "s3 ${4}" >> "$CALLS" ;;
  s3api) exit 1 ;;
  *) exit 1 ;;
esac
STUB_EOF
chmod +x "$WORK/bin/"*
export PATH="$WORK/bin:$PATH"

write_bundle() {
  local tag="$1"
  local install_text="${2:-# OL Gene ${tag}}"
  local dir="$WORK/stage/ol-gene-${tag}"
  rm -rf "$WORK/stage"
  mkdir -p "$dir"
  printf '%s\n' "$install_text" > "$dir/INSTALL.md"
  tar -C "$WORK/stage" -czf "$WORK/repo/ol-gene-docker-compose-${tag}-linux-amd64.tar.gz" "ol-gene-${tag}"
  : > "$WORK/repo/ol-gene-docker-compose-${tag}-linux-amd64.tar.gz.sha256"
}

run_publish() {
  (cd "$WORK/repo" && ./scripts/publish-onprem-bundle.sh "$1")
}

: > "$CALLS"
write_bundle 5.26.31
run_publish 5.26.31 >/dev/null 2>&1 || echo failed >> "$CALLS"
got="$(paste -sd ' ' "$CALLS")"
expected="s3 s3://b/ol-gene/5.26.31/ol-gene-docker-compose-5.26.31-linux-amd64.tar.gz s3 s3://b/ol-gene/5.26.31/ol-gene-docker-compose-5.26.31-linux-amd64.tar.gz.sha256 s3 s3://b/ol-gene/5.26.31/ol-gene-docker-compose-5.26.31-INSTALL.md"
if [[ "$got" == "$expected" ]]; then
  echo "ok    uploads archive, checksum, and prefixed INSTALL.md"
else
  printf 'FAIL  uploads archive, checksum, and prefixed INSTALL.md\n  expected: %s\n  got:      %s\n' "$expected" "$got"
  failures=$((failures + 1))
fi

: > "$CALLS"
write_bundle 5.26.31 "# OL Gene __OL_GENE_VERSION__"
run_publish 5.26.31 >/dev/null 2>&1 || echo failed >> "$CALLS"
got="$(paste -sd ' ' "$CALLS")"
if [[ "$got" == "failed" ]]; then
  echo "ok    placeholder INSTALL.md publishes nothing"
else
  printf 'FAIL  placeholder INSTALL.md publishes nothing\n  expected: %s\n  got:      %s\n' "failed" "$got"
  failures=$((failures + 1))
fi

[[ "$failures" -eq 0 ]] || { echo "$failures test(s) failed"; exit 1; }
echo "All publish tests passed"

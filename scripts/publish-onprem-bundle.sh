#!/usr/bin/env bash
# Upload an on-prem bundle to S3. Refuses to overwrite an existing object.
#
#   OL_GENE_RELEASES_BUCKET=... OL_GENE_RELEASES_URL_BASE=https://downloads.example.com \
#     ./scripts/publish-onprem-bundle.sh 5.5.1
#
# Reads ol-gene-docker-compose-<tag>-linux-amd64.tar.gz and the matching .sha256 from the
# current directory. Extracts INSTALL.md from the archive (the packager has
# already replaced __OL_GENE_VERSION__ with the tag) and uploads it next to
# the archive as ol-gene-docker-compose-<tag>-INSTALL.md. Prints the HTTPS URL.
# When GITHUB_OUTPUT is set, also writes
# bundle_url and install_url for the calling workflow step.

set -euo pipefail

tag="${1:-}"
bucket="${OL_GENE_RELEASES_BUCKET:-}"
url_base="${OL_GENE_RELEASES_URL_BASE:-}"

if [[ -z "$tag" ]]; then
  echo "Usage: ./scripts/publish-onprem-bundle.sh <tag>" >&2
  exit 1
fi
if [[ ! "$tag" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Tag must be a version like 5.5.1 (got: ${tag})" >&2
  exit 1
fi
if [[ -z "$bucket" ]]; then
  echo "OL_GENE_RELEASES_BUCKET is not set" >&2
  exit 1
fi
if [[ -z "$url_base" ]]; then
  echo "OL_GENE_RELEASES_URL_BASE is not set" >&2
  exit 1
fi

archive="ol-gene-docker-compose-${tag}-linux-amd64.tar.gz"
checksum="${archive}.sha256"
if [[ ! -f "$archive" || ! -f "$checksum" ]]; then
  echo "Missing ${archive} or ${checksum} in $(pwd)" >&2
  exit 1
fi

install_member="ol-gene-${tag}/INSTALL.md"
install_file="$(mktemp)"
trap 'rm -f "$install_file"' EXIT
if ! tar -xOf "$archive" "$install_member" > "$install_file"; then
  echo "Archive is missing ${install_member}" >&2
  exit 1
fi
if grep -q '__OL_GENE_VERSION__' "$install_file"; then
  echo "INSTALL.md still contains the version placeholder" >&2
  exit 1
fi
if ! grep -q "$tag" "$install_file"; then
  echo "INSTALL.md does not mention ${tag}" >&2
  exit 1
fi

prefix="ol-gene/${tag}"
archive_key="${prefix}/${archive}"
checksum_key="${prefix}/${checksum}"
install_key="${prefix}/ol-gene-docker-compose-${tag}-INSTALL.md"

object_exists() {
  aws s3api head-object --bucket "$bucket" --key "$1" >/dev/null 2>&1
}

if object_exists "$archive_key" || object_exists "$checksum_key" || object_exists "$install_key"; then
  echo "Refusing to overwrite s3://${bucket}/${archive_key}" >&2
  echo "Delete that key by hand, or cut a new patch version." >&2
  exit 1
fi

aws s3 cp "$archive" "s3://${bucket}/${archive_key}"
aws s3 cp "$checksum" "s3://${bucket}/${checksum_key}"
aws s3 cp "$install_file" "s3://${bucket}/${install_key}" \
  --content-type "text/markdown; charset=utf-8"

url_base="${url_base%/}"
url="${url_base}/${archive_key}"
install_url="${url_base}/${install_key}"
echo "$url"
echo "$install_url"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  echo "bundle_url=${url}" >> "$GITHUB_OUTPUT"
  echo "install_url=${install_url}" >> "$GITHUB_OUTPUT"
fi

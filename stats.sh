#!/usr/bin/env bash

# shellcheck enable=require-variable-braces

# Format with: shfmt -i=2 -ci -w stats.sh

set -euo pipefail

# Ensure required tools are installed
for tool in git jq; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Error: ${tool} not found in PATH" >&2
    exit 1
  fi
done

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# As jq arguments the blobs would hit Linux's 128 KiB per-argument limit.
# The second cat-file prints each tag's date as a JSON string before its
# blob, so jq reads them in pairs.
stats=$(
  git for-each-ref --sort=creatordate \
    --format='%(refname):readmeData.json %(creatordate:short)' refs/tags |
    git cat-file --buffer --batch-check='%(objecttype) %(objectname) %(rest)' |
    awk '$1 == "blob" { print $2, $3 }' |
    git cat-file --buffer --batch='"%(rest)"' |
    jq -nr 'inputs as $date | input | "\($date),\(.base.entries // empty)"'
)

# Don't wipe stats.out on an empty run
if [[ -z "${stats}" ]]; then
  echo "Error: no stats found, are the tags fetched?" >&2
  exit 1
fi

printf '%s\n' "${stats}" >stats.out

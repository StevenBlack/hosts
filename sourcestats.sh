#!/usr/bin/env bash

# shellcheck enable=require-variable-braces

# Format with: shfmt -i=2 -ci -w sourcestats.sh

set -euo pipefail

# Ensure required tools are installed
for tool in git rh; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Error: ${tool} not found in PATH" >&2
    exit 1
  fi
done

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# A shallow clone would silently cut the history short
if [[ "$(git rev-parse --is-shallow-repository)" == true ]]; then
  echo "Error: shallow clone, run git fetch --unshallow first" >&2
  exit 1
fi

# Every tracked hosts file
git ls-files 'alternates/*/hosts' 'data/*/hosts' 'extensions/*/hosts' |
  while IFS= read -r hosts; do
    folder=${hosts%/hosts}

    # Commits that deleted the hosts file have nothing to count
    deleted=" $(git log --diff-filter=D --format=%T -- "${hosts}" | tr '\n' ' ')"

    stats=$(
      git log --reverse --format='%T %as' -- "${hosts}" |
        while read -r tree date; do
          [[ "${deleted}" == *" ${tree} "* ]] && continue

          # rh wants a path; keep it off the loop's stdin
          domains=$(rh -q -m <(git show "${tree}:${hosts}") </dev/null) || exit 1
          if [[ ! "${domains}" =~ ^[0-9]+$ ]]; then
            echo "Error: rh printed '${domains}' for ${hosts} at ${tree}" >&2
            exit 1
          fi
          echo "${folder} ${date} ${domains}" >&2
          echo "${date},${domains}"
        done
    )

    if [[ -z "${stats}" ]]; then
      echo "Error: no commits for ${hosts}" >&2
      exit 1
    fi

    printf '%s\n' "${stats}" >"${folder}/stats.out"
  done

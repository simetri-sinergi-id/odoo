#!/usr/bin/env bash
#
# Print the allowlisted modules (.fork/keep.txt) whose code changed in
# BASE..HEAD, as a comma separated list (empty line if there are none).
#
# Usage: .fork/ci/changed-modules.sh <BASE> <HEAD>
#
# A module counts when at least one of its files changed in the range AND that
# file differs from the tree of the commit recorded in .fork/upstream-commit
# (or does not exist there). A module restored byte-identical from upstream is
# therefore not listed. Modules outside the allowlist are ignored.
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <BASE> <HEAD>" >&2
    exit 2
fi

cd "$(git rev-parse --show-toplevel)"

base=$(git rev-parse --verify "$1^{commit}")
head=$(git rev-parse --verify "$2^{commit}")
keep=$(git show "$head:.fork/keep.txt")
upstream=$(git show "$head:.fork/upstream-commit")
git cat-file -e "$upstream^{commit}"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# --no-renames: a moved file must be reported under both module paths
diff_names() {
    git -c core.quotePath=false diff --name-only --no-renames "$1" "$2" \
        -- addons odoo/addons | LC_ALL=C sort
}

diff_names "$base" "$head" >"$tmp/range"
diff_names "$upstream" "$head" >"$tmp/fork"

LC_ALL=C comm -12 "$tmp/range" "$tmp/fork" |
    sed -nE 's#^(addons|odoo/addons)/([^/]+)/.*#\2#p' |
    LC_ALL=C sort -u >"$tmp/changed"

printf '%s\n' "$keep" | sed '/^$/d' | LC_ALL=C sort -u >"$tmp/keep"

LC_ALL=C comm -12 "$tmp/changed" "$tmp/keep" | paste -sd, -

#!/bin/sh
# mk-release.sh -- tag, publish and sign a SMART release on GitHub.
#
# Usage: tools/mk-release.sh VERSION
#   VERSION as the git tag, without a "v" prefix, e.g. "26.12".
#
# Run by `make release VERSION=...` after the dist archives are built and
# tools/release-check.sh has passed (clean signed master, NEWS, free tag).
# This script does not repeat those; it:
#
#   1. Re-verifies HEAD is GPG-signed (defensive).
#   2. Creates a signed, annotated tag VERSION (if not already tagged).
#   3. Pushes the branch and the tag.
#   4. Waits for the CI run of the pushed branch commit. Failed jobs are
#      re-run up to 3 times. A macOS job that was cancelled or timed out
#      (the macOS runners are scarce: the job got no runner, or not within
#      its timeout-minutes) does not stop the release, it is reported.
#   5. GPG-detach-signs the smart-VERSION* dist archives.
#   6. Creates the GitHub release with the archives and the .sig.txt
#      files, and the notes: the NEWS section of VERSION, a Full Changelog
#      compare link, the files, and their sha256sums with the gpg-verify
#      instructions.
set -eu

version="${1:?usage: $0 VERSION}"
version="${version#v}"
tag="$version"
repo="${GH_REPO:-rurban/smart}"
gpg_fpr="${SMART_RELEASE_GPG_FPR:-38A4167B0DB69E49C5F7216CB8C28866AB27A7A2}"
branch="$(git rev-parse --abbrev-ref HEAD)"
sha="$(git rev-parse HEAD)"

echo "==> Verifying HEAD is GPG-signed..."
case "$(git log -1 --pretty=%G?)" in
    G | U) : ;;
    *)
        echo "HEAD commit is not GPG-signed. Amend it first: git commit --amend -S --no-edit" >&2
        exit 1
        ;;
esac

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "==> Tag $tag already exists, reusing it."
else
    echo "==> Tagging $tag (signed)..."
    git tag -s -m "smart release $tag" "$tag"
fi

echo "==> Pushing $branch and $tag..."
git push origin "$branch"
git push origin "$tag"

echo "==> Waiting for the CI run of $branch at $sha..."
run_id=""
for _ in $(seq 60); do
    run_id=$(gh run list --repo "$repo" --workflow CI --branch "$branch" --commit "$sha" \
        --event push --limit 1 --json databaseId --jq '.[0].databaseId // empty')
    [ -n "$run_id" ] && break
    sleep 5
done
if [ -z "$run_id" ]; then
    echo "No CI run for $branch at $sha after 5 minutes." >&2
    exit 1
fi
attempt=0
max_retries=3
while :; do
    echo "==> Watching CI run $run_id..."
    # its exit status says nothing about which jobs failed: the jobs do
    gh run watch --repo "$repo" --interval 30 "$run_id" >/dev/null || true
    failed=$(gh run view --repo "$repo" "$run_id" --json jobs \
        --jq '.jobs[] | select(.conclusion != "success" and .conclusion != "skipped") | "\(.name)\t\(.conclusion)"')
    if [ -z "$failed" ]; then
        echo "==> CI run $run_id passed."
        break
    fi
    real=$(printf '%s\n' "$failed" | awk -F'\t' '!($1 ~ /^macOS/ && ($2 == "cancelled" || $2 == "timed_out"))')
    if [ -z "$real" ]; then
        echo "==> WARNING: CI run $run_id passed but for macOS, which did not finish:" >&2
        printf '  %s\n' "$failed" >&2
        break
    fi
    if [ "$attempt" -ge "$max_retries" ]; then
        echo "CI run $run_id still fails after $max_retries re-runs:" >&2
        printf '  %s\n' "$real" >&2
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "==> CI run $run_id failed; re-running the failed jobs ($attempt/$max_retries):"
    printf '  %s\n' "$real"
    gh run rerun --repo "$repo" --failed "$run_id"
    sleep 10
done

echo "==> Signing dist archives..."
archives=""
sigs=""
for f in smart-"$version".tar.gz smart-"$version".tar.xz smart-"$version"-clean.tar.xz; do
    if [ ! -s "$f" ]; then
        echo "Missing $f. Run 'make dist VERSION=$tag' first." >&2
        exit 1
    fi
    gpg --yes --local-user "$gpg_fpr" --detach-sign --armor -o "$f.sig.txt" "$f"
    archives="$archives $f"
    sigs="$sigs $f.sig.txt"
done

echo "==> Computing checksums..."
# shellcheck disable=SC2086
checksums=$(sha256sum $archives)

echo "==> Extracting NEWS section for $version..."
changed=$(mktemp)
notes=$(mktemp)
trap 'rm -f "$changed" "$notes" "$notes.final"' EXIT
awk -v ver="$version" '
    /^\* Changes in / {
        if (found) exit
        if (index($0, "* Changes in " ver " (") == 1 || index($0, "* Changes in v" ver " (") == 1) { found = 1; next }
        next
    }
    found { print }
' NEWS | sed -e '/./,$!d' -e 's/^  //' >"$changed"
if [ ! -s "$changed" ]; then
    echo "Could not extract a NEWS section for $version." >&2
    exit 1
fi

prev_tag=$(git tag --sort=-v:refname | grep -A1 -x "$tag" | tail -n1)
{
    echo "## What's Changed"
    echo
    cat "$changed"
    echo
    if [ -n "$prev_tag" ] && [ "$prev_tag" != "$tag" ]; then
        echo "**Full Changelog**: [${prev_tag}...${tag}](https://github.com/${repo}/compare/${prev_tag}...${tag})"
        echo
    fi
} >"$notes"

echo "==> Creating GitHub release $tag..."
# shellcheck disable=SC2086
gh release create "$tag" $archives $sigs \
    --repo "$repo" \
    --title "smart release $tag" \
    --notes-file "$notes"

echo "==> Adding Files/Verification sections..."
files_section=$(gh release view "$tag" --repo "$repo" --json assets \
    --jq '.assets[] | "[\(.name)](\(.url))  "')
{
    cat "$notes"
    echo "smart-$version-clean.tar.xz is the source of the Debian and Fedora"
    echo "packages: without the texts and files whose license is not clear."
    echo
    echo "## Files"
    echo
    printf '%s\n' "$files_section"
    echo
    echo "## Verification"
    echo
    echo '```'
    printf '%s\n' "$checksums"
    echo '```'
    echo
    echo "Use the .sig.txt files to verify that the corresponding file (without the"
    echo ".sig.txt suffix) is intact. First, be sure to download both the .sig.txt file"
    echo "and the corresponding archive. Then, run a command like this:"
    echo
    echo '```'
    echo "mv archive.sig.txt archive.sig"
    echo "gpg --verify archive.sig"
    echo '```'
    echo
    echo "If that command fails because you don't have the required public key,"
    echo "then run this command to import it:"
    echo
    echo '```'
    echo "gpg --keyserver keys.openpgp.org --recv-keys ${gpg_fpr}"
    echo '```'
    echo
    echo "and rerun the 'gpg --verify' command."
} >"$notes.final"
gh release edit "$tag" --repo "$repo" --notes-file "$notes.final"

echo "Done: https://github.com/${repo}/releases/tag/${tag}"

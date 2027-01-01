#!/bin/sh
# release-check.sh -- verify a release can be cut, without tagging or
# pushing anything.
#
# Usage: tools/release-check.sh VERSION
#   VERSION as the git tag, without a "v" prefix, e.g. "26.12".
#
# Run by `make release-check VERSION=...` (and so by `make release`)
# after `make dist` has built the archives. Checks:
#
#   1. On a clean master branch, HEAD commit GPG-signed.
#   2. NEWS documents VERSION with today's date (tools/news-check.sh).
#   3. The tag VERSION does not exist yet, or points at HEAD.
#   4. The dist archives exist, the clean one leaves out the
#      Files-Excluded of pkg/debian/copyright, and it builds as a package
#      does (NATIVE=0 PREFIX=/usr): the programs find the algorithms and
#      texts they are given, and some algorithms pass smart-test.
#   5. The release tools are usable: a GPG secret key to sign with,
#      gh installed and logged in.
#   6. The Fedora and Debian packages build from the clean archive and
#      pass their checks: pkg/releaser.sh --local, which publishes
#      nothing. On Fedora only, where that script runs: skipped elsewhere.
set -eu

version="${1:?usage: $0 VERSION}"
version="${version#v}"
tag="$version"
gpg_fpr="${SMART_RELEASE_GPG_FPR:-38A4167B0DB69E49C5F7216CB8C28866AB27A7A2}"
fail=0

ok() { echo "  ok: $*"; }
bad() {
    echo "  FAIL: $*" >&2
    fail=1
}

echo "==> Git state"
branch="$(git rev-parse --abbrev-ref HEAD)"
if [ "$branch" = "master" ]; then ok "on master"; else bad "on branch $branch, not master"; fi
if [ -z "$(git status --porcelain --untracked-files=no)" ]; then
    ok "clean tree"
else
    bad "uncommitted changes"
fi
case "$(git log -1 --pretty=%G?)" in
    G | U) ok "HEAD is GPG-signed" ;;
    *) bad "HEAD is not GPG-signed (git commit --amend -S --no-edit)" ;;
esac
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    if [ "$(git rev-parse "$tag^{commit}")" = "$(git rev-parse HEAD)" ]; then
        ok "tag $tag exists at HEAD (will be reused)"
    else
        bad "tag $tag exists and points elsewhere"
    fi
else
    ok "tag $tag is free"
fi

echo "==> NEWS"
if tools/news-check.sh "$tag"; then :; else bad "NEWS not ready for $version"; fi

echo "==> Dist archives"
for f in smart-"$version".tar.gz smart-"$version".tar.xz smart-"$version"-clean.tar.xz; do
    if [ -s "$f" ]; then ok "$f"; else bad "missing $f (make dist VERSION=$tag)"; fi
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
clean="smart-$version-clean.tar.xz"
if [ -s "$clean" ]; then
    excluded=$(sed -n '/^Files-Excluded:/,/^$/{s/^Files-Excluded://;p}' pkg/debian/copyright)
    left=""
    set -f # the patterns are for tar, not for this directory
    for p in $excluded; do
        if tar tJf "$clean" --wildcards "smart-$version/$p" >/dev/null 2>&1; then left="$left $p"; fi
    done
    set +f
    if [ -z "$left" ]; then ok "$clean leaves out the Files-Excluded"; else bad "$clean has$left"; fi

    echo "==> Building from $clean as a package"
    tar xJf "$clean" -C "$tmp"
    dir="$tmp/smart-$version"
    if (cd "$dir" && make -j"$(nproc 2>/dev/null || echo 4)" NATIVE=0 PREFIX=/usr \
            all data/.textgen-stamp >build.log 2>&1); then
        ok "smart builds with NATIVE=0 PREFIX=/usr"
        tests_ok=1
        for t in bf bm hor kmp tbm qf33; do
            # shellcheck disable=SC2065 # ./test is smart-test, not test(1)
            (cd "$dir" && SMART_BINDIR=bin SMART_DATADIR=. ./test "$t" -nv >/dev/null 2>&1) || {
                tests_ok=0
                bad "smart-test $t fails"
            }
        done
        [ $tests_ok = 0 ] || ok "smart-test passes bf bm hor kmp tbm qf33"
        if (cd "$dir" && make NATIVE=0 PREFIX=/usr DESTDIR="$tmp/root" install >install.log 2>&1) &&
            [ -x "$tmp/root/usr/bin/smart" ] && [ -x "$tmp/root/usr/libexec/smart/bf" ] &&
            [ -f "$tmp/root/usr/share/smart/data/englishTexts/index.txt" ]; then
            ok "make install"
        else
            tail -20 "$dir/install.log" >&2
            bad "make install fails"
        fi
    else
        tail -20 "$dir/build.log" >&2
        bad "smart does not build from $clean"
    fi
fi

echo "==> Release tools"
if command -v gpg >/dev/null 2>&1 && gpg --list-secret-keys "$gpg_fpr" >/dev/null 2>&1; then
    ok "GPG secret key $gpg_fpr"
else
    bad "no GPG secret key $gpg_fpr (set SMART_RELEASE_GPG_FPR)"
fi
if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    ok "gh logged in"
else
    bad "gh missing or not logged in (gh auth login)"
fi

echo "==> Packages"
if grep -qs '^ID=fedora$' /etc/os-release; then
    if pkg/releaser.sh --local "$version"; then
        ok "Fedora and Debian packages build"
    else
        bad "pkg/releaser.sh --local $version"
    fi
else
    echo "  skipped: pkg/releaser.sh runs on Fedora only"
fi

if [ "$fail" -ne 0 ]; then
    echo "release-check: $tag is NOT ready" >&2
    exit 1
fi
echo "release-check: $tag is ready"

#!/usr/bin/env bash
# Download a Caravan release for this runner, check its SHA-256, install it into the tool
# cache and put it on PATH.
set -euo pipefail

repo=miyagawa/caravan
api=${GITHUB_API_URL:-https://api.github.com}
server=https://github.com

fail() { echo "::error title=setup-caravan::$*"; exit 1; }
# curl's own --retry can exit 0 after an HTTP error in some builds, so retry here
fetch() {
    local i
    for i in 1 2 3; do
        curl -fsSL "$@" && return 0
        [ "$i" = 3 ] || sleep $((i * 2))
    done
    return 1
}

case ${RUNNER_OS:-$(uname -s)} in
    Linux) os=unknown-linux-musl ;;
    macOS | Darwin) os=apple-darwin ;;
    Windows) fail "Caravan has no Windows release yet; run this job on a Linux or macOS runner" ;;
    *) fail "no Caravan release for ${RUNNER_OS:-$(uname -s)}" ;;
esac
case ${RUNNER_ARCH:-$(uname -m)} in
    X64 | x86_64 | amd64) arch=x86_64 ;;
    ARM64 | arm64 | aarch64) arch=aarch64 ;;
    *) fail "no Caravan release for the ${RUNNER_ARCH:-$(uname -m)} architecture" ;;
esac
target=$arch-$os
name=caravan-$target

version=${INPUT_VERSION:-latest}
if [ "$version" = latest ]; then
    auth=()
    [ -n "${GH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GH_TOKEN")
    json=$(fetch ${auth[@]+"${auth[@]}"} -H "Accept: application/vnd.github+json" \
        "$api/repos/$repo/releases/latest") || fail "couldn't look up the latest Caravan release"
    tag=$(printf '%s' "$json" | sed -n 's/^ *"tag_name": *"\([^"]*\)".*/\1/p' | head -n1)
    [ -n "$tag" ] || fail "couldn't find the latest Caravan release's tag"
    version=${tag#v}
else
    version=${version#v}
fi
case $version in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) fail "version must be \"latest\" or a release such as 1.0.0, not \"$INPUT_VERSION\"" ;;
esac

tool_dir=${RUNNER_TOOL_CACHE:-$HOME/.cache/setup-caravan}/caravan/$version/$arch
bin=$tool_dir/caravan

if [ -x "$bin" ] && [ -f "$tool_dir/.complete" ] && [ -z "${INPUT_CHECKSUM:-}" ]; then
    echo "Caravan $version found in the tool cache at $tool_dir"
else
    tmp=$(mktemp -d "${RUNNER_TEMP:-/tmp}/setup-caravan.XXXXXX")
    trap 'rm -rf "$tmp"' EXIT
    base=$server/$repo/releases/download/v$version
    echo "Downloading $base/$name.tar.gz"
    fetch -o "$tmp/$name.tar.gz" "$base/$name.tar.gz" \
        || fail "download failed: $base/$name.tar.gz (is $version a Caravan release?)"

    if command -v sha256sum >/dev/null; then
        got=$(sha256sum "$tmp/$name.tar.gz" | cut -d' ' -f1)
    else
        got=$(shasum -a 256 "$tmp/$name.tar.gz" | cut -d' ' -f1)
    fi
    if [ -n "${INPUT_CHECKSUM:-}" ]; then
        want=$(printf '%s' "$INPUT_CHECKSUM" | tr 'A-F' 'a-f')
        from="the checksum input"
    else
        fetch -o "$tmp/SHA256SUMS" "$base/SHA256SUMS" \
            || fail "download failed: $base/SHA256SUMS"
        want=$(awk -v f="$name.tar.gz" '$2 == f || $2 == "*" f { print $1; exit }' "$tmp/SHA256SUMS")
        [ -n "$want" ] || fail "SHA256SUMS of v$version has no entry for $name.tar.gz"
        from="SHA256SUMS"
    fi
    [ "$want" = "$got" ] || fail "checksum mismatch for $name.tar.gz: $from says $want, the download is $got"
    echo "SHA-256 $got matches $from"

    tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
    [ -f "$tmp/$name/caravan" ] || fail "$name.tar.gz has no $name/caravan"
    rm -rf "$tool_dir"
    mkdir -p "$tool_dir"
    install -m 755 "$tmp/$name/caravan" "$bin"
    touch "$tool_dir/.complete"
fi

installed=$("$bin" --version) || fail "$bin doesn't run"
echo "Installed $installed at $bin"
echo "$tool_dir" >> "$GITHUB_PATH"
{
    echo "version=${installed#caravan }"
    echo "path=$bin"
} >> "$GITHUB_OUTPUT"

#!/usr/bin/env bash
# Work out the perl Caravan will use, and from it, the OS and the dependency hash, the cache key.
set -euo pipefail

perl_path=
if [ -n "${CARAVAN_PERL:-}" ] || [ -f .perl-version ]; then
    perl_path=$(caravan perl find 2>/dev/null) || perl_path=
elif command -v perl >/dev/null; then
    perl_path=$(command -v perl)
fi
if [ -n "$perl_path" ]; then
    perl_id=$("$perl_path" -MConfig -e 'print "$^V-$Config{archname}"' 2>/dev/null) || perl_id=unknown
elif [ -f .perl-version ]; then
    # pinned but not installed yet: caravan install downloads it
    perl_id=pin-$(head -n1 .perl-version | tr -d '[:space:]')
else
    perl_id=none
fi
echo "perl-path=$perl_path" >> "$GITHUB_OUTPUT"

home=${CARAVAN_HOME:-$HOME/.caravan}
cache_dir=${CARAVAN_CACHE_DIR:-$home/cache}
prefix="setup-caravan-1-${RUNNER_OS:-unknown}-${RUNNER_ARCH:-unknown}-perl${perl_id}-"
if [ -z "${DEPS_HASH:-}" ]; then
    DEPS_HASH=none
fi
{
    echo "key=$prefix$DEPS_HASH$INPUT_CACHE_SUFFIX"
    echo "restore-key=$prefix"
    echo "paths<<SETUP_CARAVAN_EOF"
    echo "$home/builds"
    echo "$cache_dir"
    echo "SETUP_CARAVAN_EOF"
} >> "$GITHUB_OUTPUT"

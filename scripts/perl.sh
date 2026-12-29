#!/usr/bin/env bash
# Choose the perl Caravan uses: "system" (the perl on PATH) or a version Caravan downloads.
set -euo pipefail

fail() { echo "::error title=setup-caravan::$*"; exit 1; }

want=$INPUT_PERL_VERSION
if [ "$want" = system ]; then
    command -v perl >/dev/null || fail "perl-version is \"system\" but there is no perl on PATH"
    echo "CARAVAN_PERL=system" >> "$GITHUB_ENV"
    echo "Caravan will use the perl on PATH: $(command -v perl) ($(perl -e 'print $^V'))"
    exit 0
fi

log=$(mktemp "${RUNNER_TEMP:-/tmp}/setup-caravan-perl.XXXXXX")
if ! caravan perl install "$want" 2>&1 | tee "$log" >&2; then
    fail "caravan perl install $want failed. If relocatable-perl doesn't ship perl $want for this platform, install it with shogo82148/actions-setup-perl and set perl-version: system"
fi
# "Installed perl 5.42.2.0 into DIR" or "perl 5.42.2.0 is already installed in DIR": take the
# perl just installed, rather than another perl of that version elsewhere on the machine
dir=$(tail -n1 "$log" | awk '{ print $NF }')
rm -f "$log"
if [ -x "$dir/bin/perl" ]; then
    path=$dir/bin/perl
else
    path=$(CARAVAN_PERL=$want caravan perl find) || fail "caravan perl find found no perl $want after installing it"
fi
echo "CARAVAN_PERL=$path" >> "$GITHUB_ENV"
dirname "$path" >> "$GITHUB_PATH"
echo "Caravan will use $path ($("$path" -e 'print $^V'))"

#!/usr/bin/env bash
# Optional module-level tests. No FPGA synthesis/implementation or external IP.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v ghdl >/dev/null || { echo "Install GHDL with VHDL-2008 support." >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
for file in "$root"/rtl/acquisition/*.vhd "$root"/rtl/processing/*.vhd; do
    # The reverb delay is an external dependency, not an open-source replacement.
    [[ "$(basename "$file")" == reverb.vhd ]] && continue
    ghdl -a --std=08 "$file"
done
for file in "$root"/sim/*.vhd; do
    [[ "$(basename "$file")" == reverb_tb.vhd ]] && continue
    top="$(awk 'tolower($1)=="entity"{print $2; exit}' "$file")"
    test -n "$top"
    ghdl -a --std=08 "$file"
    ghdl -e --std=08 "$top"
    ghdl -r --std=08 "$top" --assert-level=error --stop-time=20ms 2>&1 | tee "$top.log"
    grep -qi 'completed successfully' "$top.log" || { echo "$top did not reach its completion report"; exit 1; }
done

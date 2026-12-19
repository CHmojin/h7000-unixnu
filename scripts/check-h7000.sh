#!/usr/bin/env bash
# Host-side checks for the h7000 device repository.
#
# usage: scripts/check-h7000.sh [path of the UniXNU checkout]
#
# Defaults to ../UniXNU next to this repository. Set CHECK_FETCH=1 to include
# "unixnu fetch" (network access, rewrites unixnu.lock); the default run is
# offline and only reads the committed pins. Set UNIXNU_UNIQUE_CHIP_ID to use a
# real platform seed instead of the documented 0000000000000636 sample.
set -euo pipefail

DEVICE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
UNIXNU=${1:-$DEVICE/../UniXNU}
UNIXNU=$(cd "$UNIXNU" && pwd)
OUT=${CHECK_OUT:-${TMPDIR:-/tmp}/h7000-check}
SEED=${UNIXNU_UNIQUE_CHIP_ID:-0000000000000636}
PROFILE="ipados-16.6.1-20G81"
CONFIG="$PROFILE/h7000"

# The iOS 16 profile is vendored in this repository; a fresh UniXNU checkout has
# no ipados-16.6.1-20G81 directory, so install it before defconfig, ADT and status
# resolve [board] os_profile.
mkdir -p "$UNIXNU/profiles/os/$PROFILE"
cp -a "$DEVICE/profiles/os/$PROFILE/." "$UNIXNU/profiles/os/$PROFILE/"

mkdir -p "$OUT"

pass() { printf 'ok   %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1" >&2; exit 1; }
have() { command -v "$1" >/dev/null || fail "missing tool: $1"; }

have dtc
have python3

printf '== h7000 host checks ==\n'
printf 'device %s\nunixnu %s\n' "$DEVICE" "$UNIXNU"

# 1. Board device tree compiles without warnings and keeps the documented nodes.
dtc -I dts -O dtb -i "$DEVICE/soc/sdm660/dts" \
    -o "$OUT/h7000.dtb" "$DEVICE/dts/h7000.dts" 2>"$OUT/dtc.log" \
    || fail "dtc: $(cat "$OUT/dtc.log")"
if [ -s "$OUT/dtc.log" ]; then
    fail "dtc warnings: $(cat "$OUT/dtc.log")"
fi
pass "dtc ($(stat -c %s "$OUT/h7000.dtb") bytes)"

# 2. ADT generation with the board memory, splash and CPU set.
python3 "$UNIXNU/scripts/make-adt.py" --dtb "$OUT/h7000.dtb" \
    --os-profile "$UNIXNU/profiles/os/$PROFILE/profile.toml" \
    --board "$DEVICE/board.toml" \
    --unique-chip-id "$SEED" --data-ramdisk --trust-cache \
    --output "$OUT/h7000.adt" >/dev/null \
    || fail "make-adt.py"
pass "make-adt.py ($(stat -c %s "$OUT/h7000.adt") bytes)"

# 3. The resolved configuration keeps the ARMv8.0 and eMMC board overrides.
"$UNIXNU/unixnu" defconfig h7000_defconfig -D "$DEVICE" >/dev/null 2>&1 \
    || fail "unixnu defconfig"
config="$UNIXNU/out/h7000/$CONFIG/.config"
grep -qx 'CONFIG_XNU_NATIVE_PAN=n' "$config" || fail "PAN override missing"
grep -qx 'CONFIG_XNU_NATIVE_UFS=n' "$config" || fail "eMMC override missing"
pass "unixnu defconfig"

# 4. Optional source fetch, then the source and patch resolution.
if [ "${CHECK_FETCH:-0}" = 1 ]; then
    "$UNIXNU/unixnu" fetch -D "$DEVICE" >/dev/null 2>&1 || fail "unixnu fetch"
    pass "unixnu fetch"
fi
"$UNIXNU/unixnu" status --json -D "$DEVICE" >"$OUT/status.json" 2>"$OUT/status.err" \
    || fail "unixnu status: $(cat "$OUT/status.err")"
python3 - "$OUT/status.json" <<'PY'
import json
import sys

status = json.load(open(sys.argv[1]))
assert status["configured"], "device is not configured"
assert status["name"] == "h7000", status["name"]
wanted = {"ArmDTPlatform", "ArmCpu", "SoftwareAES", "XnuPrelink", "DarwinBoot"}
have = {component["id"] for component in status["components"]}
missing = wanted - have
assert not missing, f"components missing: {sorted(missing)}"
assert status["patch_order"], "no architecture patches resolved"
print(f'ok   unixnu status ({len(have)} components, {len(status["patch_order"])} patches)')
PY

# 5. The assembled tree contains the board package and the source lock.
"$UNIXNU/unixnu" tree -D "$DEVICE" >/dev/null 2>&1 || fail "unixnu tree"
[ -d "$UNIXNU/out/h7000/$CONFIG/tree/kits/h7000" ] \
    || fail "tree/kits/h7000 missing"
[ -s "$DEVICE/unixnu.lock" ] || fail "unixnu.lock missing"
pass "unixnu tree"

# 6. Staged driver sources: present, and free of the old project's naming.
for source in \
    drivers/H7000Sdhci/H7000Sdhci.c drivers/H7000Touch/H7000Touch.c \
    drivers/H7000Sdhci/native/H7000Sdhci.cpp \
    drivers/H7000Block/native/H7000Block.cpp \
    drivers/H7000Input/native/H7000Input.cpp \
    drivers/H7000Power/native/H7000Power.cpp \
    drivers/H7000PMGR/native/H7000PMGR.cpp \
    drivers/H7000Display/native/NativeGOPPresenter.cpp \
    drivers/H7000Dsp/native/H7000Dsp.cpp \
    drivers/H7000Gpu/native/H7000Gpu.cpp \
    drivers/H7000HidInput/native/NativeHidInput.cpp \
    drivers/H7000KeyStore/native/NativeKeyStoreEvents.cpp \
    drivers/H7000ArmCpu/native/ArmCpu.cpp; do
    [ -s "$DEVICE/$source" ] || fail "staged source missing: $source"
done
# Reject the retired project name and its spacing/punctuation variants. The
# bracket keeps this pattern from matching its own text.
if grep -rqiE "h[a]k[ _.-]?ios|h[a]ck[ _.-]?ios|h[a]ki[ _.-]?os" "$DEVICE" --exclude-dir=.git --exclude-dir=.cache; then
    fail "retired project name found in the repository"
fi
pass "staged drivers"

# 7. Host storage logic checks (H7000Block + H7000Sdhci).
clang++ -Wall -Wextra -Werror -std=c++17 \
    -o "$OUT/h7000_block_test" "$DEVICE/drivers/H7000Block/native/tests/h7000_block_host.cpp" \
    || fail "compile h7000_block_test"
"$OUT/h7000_block_test" >/dev/null || fail "run h7000_block_test"

clang++ -Wall -Wextra -Werror -std=c++17 -I"$DEVICE/drivers/H7000Sdhci/native" \
    -o "$OUT/h7000_sdhci_test" "$DEVICE/drivers/H7000Sdhci/native/tests/h7000_sdhci_host.cpp" \
    || fail "compile h7000_sdhci_test"
"$OUT/h7000_sdhci_test" >/dev/null || fail "run h7000_sdhci_test"
pass "storage host model (H7000Block + H7000Sdhci)"

# 8. Host display logic check (H7000Display).
clang++ -Wall -Wextra -Werror -std=c++17 -I"$DEVICE/drivers/H7000Display/native" \
    -o "$OUT/h7000_display_test" "$DEVICE/drivers/H7000Display/native/tests/h7000_display_host.cpp" \
    || fail "compile h7000_display_test"
"$OUT/h7000_display_test" >/dev/null || fail "run h7000_display_test"
pass "display host model (H7000Display)"

# 9. Host input logic check (H7000Input: FocalTech FTS RMI4 + Novatek).
clang++ -Wall -Wextra -Werror -std=c++17 -I"$DEVICE/drivers/H7000Input/native" \
    -o "$OUT/h7000_input_test" "$DEVICE/drivers/H7000Input/native/tests/h7000_input_host.cpp" \
    || fail "compile h7000_input_test"
"$OUT/h7000_input_test" >/dev/null || fail "run h7000_input_test"
pass "input host model (H7000Input)"

# 10. Host GPU logic check (H7000Gpu: Adreno 512 clock / chip ID model).
clang++ -Wall -Wextra -Werror -std=c++17 -I"$DEVICE/drivers/H7000Gpu/native" \
    -o "$OUT/h7000_gpu_test" "$DEVICE/drivers/H7000Gpu/native/tests/h7000_gpu_host.cpp" \
    || fail "compile h7000_gpu_test"
"$OUT/h7000_gpu_test" >/dev/null || fail "run h7000_gpu_test"
pass "gpu host model (H7000Gpu)"

# 11. Record checker.
python3 "$UNIXNU/scripts/porting-record.py" check --device "$DEVICE" \
    || fail "porting-record.py check"

printf '== all h7000 host checks passed ==\n'

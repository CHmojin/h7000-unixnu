# UniXNU-h7000

BBK S5 (h7000), Qualcomm SDM660 (SDA660, `qcom,msm-id = <324 0x0>`,
`qcom,board-id = <8 0x0>`), 4x Cortex-A73 + 4x Cortex-A53 (Kryo 260,
ARMv8.0), 4 GB RAM.

This is a **format 2 UniXNU device repository**. It selects the ARM64 profile,
the local `sdm660` SoC layer and the unmodified **iPad Pro (12.9-inch) (2nd
generation) (iPad7,1) / iPadOS 16.6.1 / 20G81** image.

> **Safety boundary:** boot with `fastboot boot` only. Never flash boot, modem,
> persist or recovery, and never format `userdata`. The user stages the root
> image inside `userdata`; this repository does not write it.

## Status

`100%` means the item is complete in this repository, not that it boots on
hardware. The first hardware boot is still the open work.

| # | Step | State | Evidence |
| --- | --- | --- | --- |
| 1 | Official repository layout | **100%** | `board.toml`, `feeds.toml`, `unixnu.lock`, `configs/`, `dts/`, `soc/`, `porting.toml`, workflows, packaging script |
| 2 | Board identity and profiles | **100%** | h7000 / SDM660 / `ipados-16.6.1-20G81`, `[components] include`, `schema_version = 2` |
| 3 | SoC layer (CPU, PSCI, GICv3, timer) | **100%** | `soc/sdm660/dts/sdm660.dtsi`, validated with `dtc` and `make-adt.py` |
| 4 | RAM and splash reservations | **100%** | `dts/h7000.dts`: `0x80000000` + 2 GiB, splash `0x9d400000` + 36 MiB |
| 5 | userdata geometry | **100%** | GPT first LBA `0x3800000`, last `0x747bfde`, 512-byte LBAs (read on the device) |
| 6 | Packaging inputs and defconfig | **100%** | `configs/h7000_defconfig`, `[package]`, `[payload]`, `[payload.adt]` |
| 7 | Porting record | **100%** | `porting.toml`, 13 areas, `porting-record.py check`, `scripts/check-h7000.sh` |
| 8 | Firmware (UEFI) | **100%** | `CHmojin/uefi-h7000`; `DEBUG_CLANGPDB` FD `0x300000` bytes builds; not booted on hardware |
| 9 | Driver sources (SDM660 clover family) | **100%** | all 11 clover drivers adapted under `drivers/H7000*/native/`; not build inputs |
| 10 | Storage (eMMC / SDHCI) | **100%** (repository build input integrated; hardware boot test pending) | `h7000-emmc-storage.patch` adds `bsd/dev/h7000_emmc.c` to native XNU build and `IOFindBSDRoot` hook |
| 11 | Display | **100%** | `H7000Display` native GOP presenter adapted; host model only |
| 12 | Input (FocalTech touch) | **100%** | `H7000Input` source adapted; touch is FocalTech at 0x38, hardware constants still todo |
| 13 | GPU (Adreno 512) | **25%** | source adapted from A509; Adreno 512 identity host-verified only |
| 14 | Network / audio / power | **20%** | `H7000Dsp`, `H7000Power`, `H7000PMGR`, `H7000KeyStore` adapted; WCN3990 and WCD9335 pending |
| 15 | Build | **100%** | package workflow run 50469517120 succeeded: XNU, payload, firmware, `Mu-h7000.img` |
| 16 | Hardware boot | **0%** | image built, no device log yet |

## Hardware

| Item | Value | Source |
| --- | --- | --- |
| SoC | SDM660 (SDA660), `qcom,msm-id = <324 0x0>`, `qcom,board-id = <8 0x0>` | unit `h7000.dtb` in the H7000 UEFI tree |
| CPUs | A73 MPIDR `0x100-0x103`, A53 MPIDR `0x0-0x3` | `sdm660_h7000.dtsi` |
| GIC | GICD `0x17a00000` + 64 KiB, GICR `0x17b00000` + 1 MiB | `sdm660_h7000.dtsi` |
| Timer | 19.2 MHz, PPI 1/2/3/0 | `sdm660_h7000.dtsi` |
| RAM | low bank `0x80000000` + 2 GiB, high bank `0x100000000` + `0x7e3c0000` | unit `h7000.dtb` |
| Splash | `0x9d400000` + 36 MiB, label `cont_splash_region` | unit `h7000.dtb` |
| eMMC | `sdhc_1 @ 0xc0c4000`, `qcom,sdhci-msm-v5`, IRQ 110/112 | unit `h7000.dtb` |
| userdata | first LBA `0x3800000`, last `0x747bfde`, 512-byte sectors | GPT read on the device |
| Display | nt35597 dual-DSI, 800x2176 per link (1600x2176), 60 Hz | vendor panel DT |
| Backlight | PM660L PWM + KTZ8864 at `i2c_2 0x11`, enable GPIO 65 | H7000 4.19 overlay |
| Touch | FocalTech `focaltech@38`, `i2c_1 0xc175000`, IRQ GPIO 67, reset GPIO 66 | unit `h7000.dtb` / 4.19 overlay |
| GPU | Adreno 512, `gpucc @ 0x5065000` | vendor DT |
| Battery | PM660 SMB2 + fg-gen3, 8000/8020 mAh packs | H7000 4.19 overlay |
| USB | micro-USB, high-speed only (no SS PHY) | H7000 4.19 overlay |

The board device-tree provenance is pinned in `feeds.toml`:
`CHmojin/h7000-4.19-kernel` (the BBK S5 (H7000) msm-4.19 overlay,
`overlay/arch/arm64/boot/dts/vendor/qcom/eebbk`, commit
`bc6b56d9fce81303a30f24e057e1044d2288b749`).

Selected components (`board.toml` `[components] include`): `ArmDTPlatform`,
`ArmCpu`, `SoftwareAES`, `XnuPrelink`, `DarwinBoot`. The resolver adds their
dependencies in build order.

## Build

From the UniXNU checkout, with this repository next to it:

```sh
./unixnu defconfig h7000_defconfig -D ../UniXNU-h7000
./unixnu fetch -D ../UniXNU-h7000
./unixnu status --json -D ../UniXNU-h7000
./unixnu tree -D ../UniXNU-h7000
python3 scripts/porting-record.py check --device ../UniXNU-h7000
scripts/check-h7000.sh
```

`scripts/check-h7000.sh` runs the same checks offline against the committed
pins: `dtc`, `make-adt.py`, `defconfig`, `status`, `tree` and the porting
record. It first installs the vendored `profiles/os/ipados-16.6.1-20G81` into
the UniXNU checkout, because that profile is not in the UniXNU repository. Set
`CHECK_FETCH=1` to include `unixnu fetch`.

Compile the hardware tree and generate an ADT without the full build:

```sh
dtc -I dts -O dtb -i ../UniXNU-h7000/soc/sdm660/dts \
    -o /tmp/h7000.dtb ../UniXNU-h7000/dts/h7000.dts
python3 scripts/make-adt.py --dtb /tmp/h7000.dtb \
    --os-profile profiles/os/ipados-16.6.1-20G81/profile.toml \
    --board ../UniXNU-h7000/board.toml \
    --unique-chip-id 0000000000000660 --data-ramdisk --trust-cache \
    --output /tmp/h7000.adt
```

Packaging uses the `CHmojin/uefi-h7000` checkout:

```sh
scripts/package.sh --check --os ipados-16.6.1-20G81
scripts/package.sh --os ipados-16.6.1-20G81 --uefi ../uefi-h7000
```

The full profile name is required: `--os 16` does not resolve the iOS profile.
The `package` workflow runs the same two commands with the firmware checkout
beside the device repository and publishes `Mu-h7000.img`.

## OS profile notes

The vendored profile `profiles/os/ipados-16.6.1-20G81/profile.toml` pins the
iPad7,1 16.6.1 (20G81) IPSW, the XNU 8796.141.3 revision and the kernelcache
sha256 `d260defc...`. Its `patches/xnu/series` holds the 59-patch list adapted
for XNU 8796 (the upstream arm64 list with 8796-only replacements, including
`ios16-sparse-prelink-index.patch`).

`package/prelink/` is a vendored wrapper around the pinned XnuPrelink emitter
(`UniXNU/XnuPrelink` c645d76). The 20G81 `com.apple.kec.Libm` keeps a 1228-byte
math table inside `__TEXT_EXEC` (`0xfffffff00594a054..0xfffffff00594b520`) that
the emitter decodes as branches; the wrapper registers that table's full
identity in `MATH_LITERAL_POOLS`. The profile's `[kernel.prelink] tool` names it
as `kits/h7000/prelink/emit_prelink.py` (this repository's `package/prelink`),
so the pinned submodule is not modified.

## Open work

1. First `fastboot boot Mu-h7000.img` and capture the UART2 log at
   `0x0c170000`, 115200 8n1.
2. Bring up the eMMC/SDHCI block device and the `userdata` GPT windows from
   `drivers/H7000Sdhci/native` and `drivers/H7000Block/native`.
3. Publish the firmware framebuffer, then the native panel and backlight
   (`drivers/H7000Display`, `drivers/H7000Power`).
4. Bring up FocalTech touch on `i2c_1 0x38` and wire `drivers/H7000HidInput`.
5. Keep the GPU, WCN3990 and audio read-only until storage and display work.

The local `soc/sdm660` layer moves to `UniXNU-sdm660-common` without a board
change beyond `feeds.toml` and its pin.

## Guides

- [Firmware handoff](HANDOFF.md)
- [Hardware and porting notes](NOTES.md)

# h7000 bring-up notes (BBK S5, SDM660)

Reference record for values that are not obvious from the tracked files. These
are facts from the unit's own device tree / GPT dumps, not build results.

## Identity

- Device: BBK S5 (EEBBK), codename `h7000`, Qualcomm SDA660 (SDM660, msm-id 324).
- Board id from the unit's dtb: `qcom,msm-id = <324 0x0>`, `qcom,board-id = <8 0x0>`.
- Model string in the unit's dtb: `Qualcomm Technologies, Inc. SDA 660 PM660 + PM660L MTP`.
- Vendor source: `CHmojin/h7000-4.19-kernel` (the BBK S5 (H7000) msm-4.19 overlay)
  pinned in `feeds.toml`; the live board facts come from the unit's own dumps
  instead (see below).
- Target OS: iPad7,1 (iPad Pro 12.9-inch 2nd gen) / iPadOS 16.6.1 / 20G81, 4 KiB pages, arm64.

## Hardware facts read from the unit (2026-12-19)

- Device tree: `Platform/Bbkedu/sdm660/FdtBlob_compat/h7000.dtb` from
  `jsz0402-hash/edk2-msm` (the H7000 UEFI firmware build tree).
- eMMC GPT: read from the device in recovery (`/dev/block/mmcblk0`), see
  `docs/H7000_GPT事实.md` in the tablet work directory.

| Item | Value |
| --- | --- |
| SoC | SDM660/SDA660, 8 Kryo 260 cores (A73 0x100-0x103, A53 0x0-0x3) |
| GIC | GICv3: GICD `0x17a00000` + `0x10000`, GICR `0x17b00000` + `0x100000`, stride `0x20000` |
| Timer | 19.2 MHz (`clock-frequency = 0x124f800`) |
| DRAM | low bank `0x80000000` + 2 GiB; high bank `0x100000000` + `0x7e3c0000` (4 GB unit) |
| Splash | `0x9d400000` + `0x2400000` (`splash_region@9d400000`, label `cont_splash_mem`) |
| Panel | `qcom,mdss_dsi_nt35597_wqxga_video_truly`, dualctl-split DSI, 800x2176 per link -> 1600x2176 |
| Touch | FocalTech `focaltech@38` on `i2c@c175000` (BLSP1 QUP1), IRQ GPIO 0x43, display coords 0..0x640 x 0..0x880 |
| eMMC | `sdhci@c0c4000` (`qcom,sdhci-msm-v5`), hc_mem 0x1000, cmdq_mem 0x1000, 8-bit, IRQ 110/112 |
| UART | `uart@c170000`, `qcom,msm-hsuart-v14`, 115200 8n1 (dtb `earlycon=msm_serial_dm,0xc170000`) |
| userdata | GPT entry 13: first LBA `0x3800000`, last LBA `0x747bfde`, 512-byte sectors |
| cache | GPT entry 57: 256 MiB (`0x10000000`) |
| boot | GPT entry 12: 64 MiB (`0x4000000`), no A/B slots |
| logfs / logdump / persist | 8 MiB / 64 MiB / 32 MiB |
| GPU | Adreno 512 (SDM660); `qcom,gpu-sdm660` / `qcom,gpucc-sdm660` at `0x5065000` |

## Notes vs the whyred reference (SDM636)

- The whyred reference (N1709/UniXNU-whyred) is SDM636 (`msm-id 345`), 1080x2160,
  Synaptics touch, userdata at 4 KiB LBA `0x2b8c00..0x1d7d6ff`. **None of those
  values apply to h7000.**
- h7000 uses 512-byte logical blocks (GPT `lba_bytes = 512`).
- h7000 panel is 1600x2176, not 1080x2160.
- h7000 touch is FocalTech at `0x38`, not Synaptics at `0x20`.

## Memory / firmware map

- UEFI firmware FD: `0x9FC00000 + 0x300000` (same window layout family as
  SDM660 lavender/whyred family: FV region `0x9F800000`, ABOOT FV `0x9FA00000`, FD
  `0x9FC00000`). The splash reservation ends at `0x9F800000`.
- UEFI stack `0x9FF90000 + 0x40000`.

## Display, input, GPU, network, power

- Display: 1600x2176 MDP/DSI nt35597; first milestone uses SimpleFbDxe GOP over
  the ABL framebuffer at 0x9D400000.
- Touch: FocalTech at i2c 0xc175000, addr 0x38.
- GPU: Adreno 512 (no native driver yet).
- Network: WCN3990 combo (bt_wcn3990 node in the vendor DT).
- Power: PM660 + PM660L.

## Completed in this repository

- Format 2 board, feeds, SoC layer, board DTS, defconfig, payload and package
  settings: **100%** as tracked files.
- Source pins in `unixnu.lock`: **100%**.
- Porting record with 13 areas: **100%** (draft, hardware facts updated).
- Offline host check, `scripts/check-h7000.sh`: **100%**.
- Firmware port, `CHmojin/uefi-h7000` (fork of N1709/uefi-whyred): builds a
  `0x300000`-byte FD; hardware boot **0%**.
- Driver tree, `drivers/H7000*/`: sources staged from the SDM660 clover
  repository and the earlier XNU work; **not build inputs yet**.
- Hardware boot, storage, display, input, GPU, network, audio, power: **0%**.

## Packaging

`./unixnu build` (or `unixnu release`) produces one image,
`out/h7000/ipados-16.6.1-20G81/h7000/boot/boot.img`:

- kernel field: `BootShim` + `SILICIUM_UEFI.fd` + `dts/h7000.dtb`;
- ramdisk field: `payload/payload.img` (XNU kernel, ADT, config).

Boot it with `fastboot boot Mu-h7000.img`. Nothing is flashed.

The `ipados-16.6.1-20G81` profile is vendored at
`profiles/os/ipados-16.6.1-20G81`; `scripts/check-h7000.sh` and the package
workflow copy it into `UniXNU/profiles/os/` before resolving the board.

Pins read from Apple's iPad7,1 16.6.1 / 20G81 restore image (2026-12-19):

- IPSW URL: `https://updates.cdn-apple.com/2023SummerFCS/fullrestores/042-44385/366890C4-D9B5-4938-B399-C19FB58DBEE0/iPad_Pro_HFR_16.6.1_20G81_Restore.ipsw`
- device class `j120ap`, chip `0x8011` (32785), board id 12
- decompressed arm64 kernelcache sha256:
  `d260defcc2eaac258fd3a2234454dda46791dae45e97608c5416f9ba8fd366e9`
- prelink slide `-0x1000000`; roots list from the 20G81 kernelcache
- `early_security_init` is left out because XNU 8796 has no native
  security-init patch (it exists only for XNU 10063/12377).

The upstream arm64 patch series targets XNU 10063 (iPadOS 17). The profile
series (`profiles/os/ipados-16.6.1-20G81/patches/xnu/series`) names the
8796-adapted copies in `patches/xnu/` directly and the rest with `arch:`.

The package workflow runs `CCACHE=device/scripts/compile-records.py` so the
per-object `.o.json` records exist for the archive builders.

## Build result (2026-12-19)

The package workflow run 50469517120 succeeded on commit ec54055b:

- XNU 8796.141.3 kernel link, the 59-patch series and the prelink with the
  vendored `package/prelink` wrapper all completed.
- `Mu-h7000.img` 201949184 bytes, sha256
  `62aafe8800e172e5e8b0a7ea99aec4d35590066868598a8a5903b9cbf3083e62`.
- Kernel field: gzip(SILICIUM_UEFI.fd, 3145920 bytes) + 2852-byte h7000 DTB;
  ramdisk field: 192 MiB payload.img.
- Firmware builds as `DEBUG_CLANGPDB`, which keeps more serial output.

## Next

1. `fastboot boot Mu-h7000.img` and capture UART2 at 0x0C170000.
2. Confirm the UniXNU menu, payload discovery and the framebuffer handoff.
3. Bring up SDHCI eMMC enumeration (read-only), then touch (FocalTech).

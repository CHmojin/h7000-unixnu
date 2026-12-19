#!/usr/bin/env python3
"""H7000 prelink entry for the pinned XnuPrelink emitter.

The pinned XnuPrelink kit (UniXNU/XnuPrelink c645d76) refuses the 20G81
kernelcache because com.apple.kec.Libm keeps a 1228-byte math table inside
__TEXT_EXEC (0xfffffff00594a054..0xfffffff00594b520 in the original image).
instruction_inventory() decodes that table as TBZ instructions and raises
"External PC-relative encoding ... no instruction rewrite supported".

The table is the same one the mondrian and houji boards register: its full
identity is checked by the emitter (prefix + sha256), so this wrapper only adds
the pool to MATH_LITERAL_POOLS and leaves every other check in place. Nothing
in the pinned submodule is modified.

Note: the original emit_prelink.py imports `native_prelink` from a sibling
module; this directory ships the same c645d76 copy so the wrapper works when
copied into kits/H7000Prelink.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import emit_prelink_orig as orig  # noqa: E402

# iPad Pro 12.9-inch (2nd generation), iPadOS 16.6.1 (20G81), kernelcache
# sha256 d260defc...: the Libm math table inside __TEXT_EXEC, after the RET at
# offset 0x1050 and before the next function prologue.
INLINE_DATA = (
    ('0000807f0000004100008040db0f493f', 1228,
     '73df5b757c53532583e3686b7d93df11ec1f5dd8c201d05502654a7812cc385f'),
)
orig.MATH_LITERAL_POOLS = tuple(orig.MATH_LITERAL_POOLS) + INLINE_DATA

if __name__ == '__main__':
    orig.main()

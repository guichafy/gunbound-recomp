"""Run the pinned Turtle SS spawner and fragment contacts in Unicorn."""

import hashlib
import json
from pathlib import Path
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tests/tools/shot_damage_audit"))
from native_matrix import setup  # noqa: E402


def generate():
    ice, rows = setup(ROOT / ".tools/gunbound-client")
    emu = ice.emu
    mask = ROOT / "assets/xfs/maps/mos/foreground.png"
    assert (
        hashlib.sha256(mask.read_bytes()).hexdigest()
        == "82f4e3c99d298ad74544d258f718f572e7fd7f3102d5a3613235885d350cdda9"
    )
    e, world = ice.machine()
    for kind in [1, 11, 15]:
        for i, value in enumerate(rows[kind]):
            e.setcell(world + 0xF0384 + kind * 0xB1AC + i * 0x224, value)

    image = Image.open(mask)
    w, h = image.size
    terrain = e.alloc(w * h)
    e.uc.mem_write(terrain, image.getchannel("A").point([0] + [1] * 255).tobytes())
    e.w32(world + 0x6A7720, w)
    e.w32(world + 0x6A7724, h)
    e.w32(world + 0x6A773C, terrain)
    e.uc.reg_write(emu.UC_X86_REG_FPCW, 0x37F)
    e.call(0x4F1EB0)
    e.setcell(0xE9BED8, 360)
    # Omit visual resources and publication. Keep the real child constructor,
    # material initialization and registration order (EDI at 4f2fb0).
    e.hook_fn(0x4017D0, lambda _: 0, pop=4)
    e.hook_fn(0x461C60, lambda _: 0, pop=4)
    children = []
    e.hook_fn(0x4F2FB0, lambda m: children.append(m.uc.reg_read(emu.UC_X86_REG_EDI)))
    # The recorded shot supplies muzzle, velocity and acceleration in 24.8.
    # Compute the 44th position without any Godot contact or fragment input.
    parent = e.alloc(0x5000)
    for off in range(0x40, 0x3F00, 0x224):
        e.setcell(parent + off, 0)
    for off, val in [
        (0x40, 78659 + 44 * 2585),
        (0x264, 344578 - 44 * 7552 + (44 * 43 // 2) * 250),
        (0x488, 2585),
        (0x6AC, -7552 + 44 * 250),
        (0xAF4, 0),
        (0xD18, 250),
    ]:
        e.setcell(parent + off, val)
    for fp, offset in [(0x40, 0xF54), (0x264, 0x1178)]:
        e.setcell(parent + offset, e.getcell(parent + fp) >> 8)
    e.call(0x4585E0, esi=parent)
    e.call(0x432850, args=[parent, 6])
    assert e.uc.reg_read(emu.UC_X86_REG_EIP) == emu.RET_SENTINEL and len(children) == 6
    assert all(e.r32(c) == 0x555C34 for c in children)
    # No columns, cosmetic particles or other actors in the flight corridor.
    for va, pop in (
        (0x436DC0, 12),
        (0x436EC0, 8),
        (0x436BD0, 12),
        (0x4510F0, 4),
        (0x451030, 4),
        (0x4511B0, 4),
    ):
        e.hook_fn(va, lambda _: 0, pop=pop)
    offsets = {}
    targets = {}
    for kind in (15, 1):
        actor = ice.target(e, [0] * 4, source_type=kind)
        e.call(0x41C360, args=[world, actor], ecx=kind)
        targets[kind] = actor
        samples = []
        for angle in (-30, -24, -23, -14, -13, 0, 5, 6, 15, 16, 30):
            e.setcell(actor + 0x62F8, angle)
            dx = e.call(0x45F300, args=[actor])
            samples.append(
                [angle, dx if dx < 2**31 else dx - 2**32, e.call(0x45F5D0, ecx=actor)]
            )
        offsets["mage" if kind == 1 else "aduka"] = samples
    # Give 450e10 a one-actor list. It calls the real 45d640 with the Mage
    # hotspot and angle at the split, held fixed for independent first hits.
    actor = targets[1]
    registry = e.alloc(32)
    sentinel = e.alloc(32)
    e.w32(registry + 16, actor)
    e.w32(actor + 16, sentinel)
    e.w8(sentinel + 21, 1)
    e.hook_fn(
        0x4F2F90,
        lambda m: registry if m.uc.reg_read(emu.UC_X86_REG_EDX) == 0x186A1 else 0,
    )
    for off, val in ((0x90C, 919), (0xB30, 1386), (0x62F8, 16)):
        e.setcell(actor + off, val)
    e.set_flag(actor + 0x908, True)
    e.set_flag(actor + 0xBFF7, False)

    # Stop after each acceleration or as soon as the engine confirms contact,
    # before any damage, terrain edits or publication. Reset SEH after early exit.
    def stop(m):
        m.uc.emu_stop()

    e.watch[0x457368] = stop
    e.watch[0x45834C] = stop
    mobile_hits = []
    # 45daf8 returns AL=1 from the native actor hit test.
    e.watch[0x45DAF8] = lambda m: mobile_hits.append(True)
    hits = []
    live = dict(enumerate(children))
    for tick in range(1, 25):
        for i, c in reversed(list(live.items())):
            mobile_hits.clear()
            e.w32(emu.TIB, 0xFFFFFFFF)
            e.call(e.r32(e.r32(c) + 0x18), ecx=c)
            pc = e.uc.reg_read(emu.UC_X86_REG_EIP)
            assert pc in (0x457368, 0x45834C), hex(pc)
            if pc == 0x457368:
                point = [e.getcell(c + k) for k in (0xF54, 0x1178)]
                surface = bool(e.r8(terrain + point[1] * w + point[0]))
                assert surface != bool(mobile_hits)
                hits.append([tick, i, *point, 1 if mobile_hits else -1])
                del live[i]
    assert not live and not e.unmapped
    return {"contacts": hits, "offsets": offsets}


if __name__ == "__main__":
    print(json.dumps(generate(), separators=(",", ":")))

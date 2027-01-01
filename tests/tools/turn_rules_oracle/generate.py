"""Execute the battle-rule routines around the common damage in the pinned PE.

Requires Unicorn 2.1.4, .tools/gunbound-client/{GunBound.gme,characterdata.dat}.
Run from the repository root: python tests/tools/turn_rules_oracle/generate.py
Writes tests/fixtures/turn_rules_native.json. No Godot code is imported.
"""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location("native_matrix", ROOT / "tests/tools/shot_damage_audit/native_matrix.py")
matrix = importlib.util.module_from_spec(spec)
spec.loader.exec_module(matrix)

ACTIVE, LOCAL, STATS = 0x621E4, 0x621E0, 0x1120
HP, MAX_HP, SHIELD, MAX_SHIELD, PAUSE = 0x6968, 0x6744, 0x6FD4, 0x6DB0, 0xC2AC
BLOOD, POWER_UP, BUNGE = 0xBFC4, 0xBFC7, 0xBFCA
ITEM_FLAGS = (0xBFBE, 0xBFC1, BLOOD, POWER_UP, BUNGE, 0xBFCD, 0xBFD0, 0xBFD3, 0xBFD6)
# 4cc5c0 arguments (two_slots, item): Energy Up 2, Energy Up 1 and Blood.
ITEMS = {"energy_up_2": (1, 7), "energy_up_1": (0, 7), "blood": (0, 3)}


class Rules(matrix.Oracle):
    def __init__(self, ice, rows):
        super().__init__(ice, rows)
        for cell, value in ((0x794BF0, 15), (0x794E48, 80)):  # 40d9d2, 40da6e
            self.e.setcell(cell, value)
        self.e.w32(self.world + ACTIVE, self.actor)
        self.e.w32(self.world + LOCAL, self.actor)
        self.e.set_flag(self.world + 0x6A7F74, True)   # no camera publication
        self.e.set_flag(self.world + 0x67E3CC, False)  # no event mode
        self.e.set_flag(self.world + 0x5B818, False)
        self.e.setcell(self.world + 0x3B49C, 99)       # not the local pilot's turn

    def run(self, va, **registers):
        self.e.heap = self.transient_heap
        result = self.e.call(va, **registers)
        if self.e.unmapped or self.e.uc.reg_read(self.ice.emu.UC_X86_REG_EIP) != self.ice.emu.RET_SENTINEL:
            raise ValueError(f"PE routine at {va:#x} did not return cleanly")
        return result

    def mobile(self, kind, health=0):
        e, actor = self.e, self.actor
        e.uc.mem_write(actor, bytes(0x20000))
        e.w32(actor, self.actor_vtable)
        e.setcell(actor + 0x1A2C, kind)
        e.setcell(self.world + 0x50AD0, health)
        e.setcell(self.world + 0x508AC, 0)
        self.run(0x41C360, args=(self.world, actor), ecx=kind)
        for flag in ITEM_FLAGS + (0xBFF7, 0x8BA8, 0x8BAB, 0x8BAE, 0x8BB1, 0x8BB4):
            e.set_flag(actor + flag, False)
        e.set_flag(actor + 0x8BBD, True)

    def percent(self, true_aim, flag):
        self.mobile(4)
        self.e.w8(self.actor + 0x651C, true_aim)
        if flag:
            self.e.set_flag(self.actor + flag, True)
        return self.run(0x45F840, ebx=self.actor)

    def zones(self, kind):
        self.mobile(kind)
        result = []
        for second, special in ((0, 0), (1, 0), (0, 1)):
            self.e.set_flag(self.actor + 0x8BB7, second)
            self.e.set_flag(self.actor + 0x8BBA, special)
            inside = []
            for angle in range(1, 181):
                self.e.setcell(self.actor + 0x4948, angle)
                if self.run(0x45EC30, eax=self.actor) & 0xFF:
                    inside.append(angle)
            assert inside == list(range(inside[0], inside[-1] + 1))
            # Nak and Aduka aim backwards (130..170); the port mirrors them.
            low, high = inside[0], inside[-1]
            result.append([180 - high, 180 - low] if low >= 90 else [low, high])
        return result

    def turn(self, kind, shield, points, pause=0):
        self.mobile(kind)
        self.e.setcell(self.actor + HP, 300)
        self.e.setcell(self.actor + SHIELD, shield)
        self.e.w32(self.actor + PAUSE, pause)
        self.e.setcell(self.world + 0x50F18, points)
        self.run(0x439E40, args=(0,))
        assert self.e.getcell(self.actor + HP) == 300  # no health regeneration
        return [self.e.getcell(self.actor + SHIELD), self.e.r32(self.actor + PAUSE)]

    def item(self, kind, name, missing):
        """HP after the item, from `missing` points below the maximum."""
        self.mobile(kind)
        maximum = self.e.getcell(self.actor + MAX_HP)
        self.e.setcell(self.actor + HP, maximum - missing)
        self.run(0x4CC5C0, args=(0, *ITEMS[name]))
        return self.e.getcell(self.actor + HP)

    def spawn(self, kind, weapon, divisor, bunge):
        """Real spawner 42bbb0: 41da80, then the Bunge branch at 42d6aa."""
        e = self.e
        self.mobile(kind)
        e.set_flag(self.actor + BUNGE, bunge)
        e.heap = self.transient_heap
        shells = []
        e.watch[0x41DA80] = lambda em: shells.append(em.r32(em.uc.reg_read(self.ice.UC_X86_REG_ESP) + 8))
        e.hook_fn(0x4F2FB0, lambda em: em.uc.emu_stop())  # object registry: shell is complete
        e.call(0x42BBB0, args=(0, 8, kind, weapon, 0, 100, 100, 45, 200, 100, 0, 100, divisor))
        assert shells and not e.unmapped
        return bytes(e.uc.mem_read(shells[0], 0x5000))


def off_zone(ice, rows):
    """45db20 at 100% and 80% for the five Armor T1 contacts of test_shot_damage."""
    oracle = matrix.Oracle(ice, rows, native_tilt=True)
    setcell, percent = oracle.e.setcell, 100
    oracle.e.setcell = lambda address, value: setcell(address, percent if address == oracle.shell + 0x17E4 else value)
    result = []
    for target, dx, dy, attack, defense, force, tilt in (
            (2, 13, 9, 0, 0, 0, 0), (2, 8, 3, 0, 0, 0, 30), (15, 13, 12, 0, 0, 0, 0),
            (2, 13, 9, 50, -50, 20, 0), (2, 13, 9, -50, 50, 0, 0)):
        amounts = []
        for percent in (100, 80):
            amounts.append(oracle.hit(oracle.initialize(4, 0, attack), oracle.body(target, defense),
                                      dx=dx, dy=dy, force=force, hp=1100, tilt=tilt)[11])
        result.append(amounts)
    return result


def main():
    client = ROOT / ".tools/gunbound-client"
    ice, rows = matrix.setup(client)
    rules = Rules(ice, rows)
    e = rules.e
    e.hook_fn(0x4206F0, lambda _: rules.actor, pop=4)  # list lookup → the controlled actor
    e.hook_fn(0x43A670, lambda _: 0)                   # end of the previous turn's presentation
    kinds = {index + 1: kind for index, kind in enumerate(matrix.NATIVE_TYPES)}
    shielded = (1, 8, 9, 10)
    data = {
        "source": {"pe": ice.SHA, "dat": ice.DAT_SHA},
        "percent": {name: [rules.percent(1, flag), rules.percent(0, flag)]
                    for name, flag in (("", 0), ("blood", BLOOD), ("power_up", POWER_UP))},
        "zones": {str(key): rules.zones(kind) for key, kind in kinds.items()},
        "health": {}, "items": {}, "turn": [], "emp": [], "bunge": [],
    }
    for key, kind in kinds.items():
        points = {}
        for value in (-50, -1, 0, 1, 25, 50):
            rules.mobile(kind, value)
            points[str(value)] = e.getcell(rules.actor + MAX_HP)
        data["health"][str(key)] = points
        data["items"][str(key)] = {name: [rules.item(kind, name, missing) for missing in (600, 10)] for name in ITEMS}
    for key in shielded + (5, 12):
        kind = kinds[key]
        maximum = rows[kind][23]
        for shield, points in ((0, 0), (0, 10), (0, 50), (0, -50), (maximum - 10 if maximum else 0, 0)):
            data["turn"].append([key, shield, points, rules.turn(kind, shield, points)[0]])
    shield, pause = 0, 4
    for _ in range(6):  # 48db8d writes 4 next to shield = 0
        shield, pause = rules.turn(kinds[1], shield, 0, pause)
        data["emp"].append([shield, pause])
    e.set_flag(rules.world + 0x6A7F74, False)  # 45db20 only deals damage outside the replay state
    target = rules.body(2, 0)
    for shooter, weapon, divisor in ((4, 0, 1), (2, 0, 4), (2, 1, 6), (1, 0, 1), (11, 1, 1)):
        for bunge in (False, True):
            state = rules.spawn(kinds[shooter], weapon, divisor, bunge)
            e.uc.mem_write(rules.shell, state)
            dimension = e.getcell(rules.shell + 0x24C0)
            shot = {"state": state, "shooter": shooter, "weapon": weapon, "attack": 0}
            amounts = [rules.hit(shot, target, dx=dx)[11] for dx in range(0, 80, 10)]
            data["bunge"].append([shooter, weapon, bunge, dimension, amounts])
    data["off_zone"] = off_zone(ice, rows)
    path = ROOT / "tests/fixtures/turn_rules_native.json"
    path.write_text(json.dumps(data, separators=(",", ":")) + "\n")
    print(json.dumps(data, indent=None)[:3500])


if __name__ == "__main__":
    main()

"""Probe 431d90 after setup, before virtual dispatch. Requires the pinned PE and Unicorn."""
from pathlib import Path

from native_matrix import Oracle, setup


def observe(oracle, kind, weapon, divisor, caller_flag, attack=0, dig=0):
    e, shell = oracle.e, oracle.shell
    e.uc.mem_write(shell, bytes(0x5000))
    e.setcell(oracle.world + 0x50688, attack)
    e.setcell(oracle.world + 0x50464, dig)
    e.set_flag(oracle.world + 0x5B818, False)
    e.hook_fn(0x406610, lambda _: 0, pop=4)  # Disable stage dimension modifier.
    e.watch[0x4322F3] = lambda machine: machine.uc.emu_stop()
    # 431fa9 pushes literal SS=1. The caller flag becomes the initializer's
    # divisor (0 and 1 both produce 1). [esp+8cc] divides the final cells.
    args = [0] * (0x8CC // 4 - 1) + [divisor, caller_flag]
    e.call(0x431F9C, args=args, edi=kind, esi=shell, ebx=weapon)
    assert not e.unmapped and e.uc.reg_read(oracle.ice.emu.UC_X86_REG_EIP) == 0x4322F3
    return tuple(e.getcell(shell + offset) for offset in (0x1E54, 0x24C0, 0x2B2C, 0x15C0))


if __name__ == "__main__":
    probe = Oracle(*setup(Path(".tools/gunbound-client")))
    for inputs in [(3, 0, 2, 1), (7, 0, 1, 0), (7, 1, 1, 0), (7, 0, 1, 1), (7, 0, 2, 0)]:
        for points in (0, 3, 50, -3):
            print(inputs, points, observe(probe, *inputs, points, points))

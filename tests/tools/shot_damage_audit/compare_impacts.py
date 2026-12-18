"""Compare direct Godot impacts to 41da80 -> 45db20 with the caller's divisor."""

import argparse
import csv
from collections import Counter
from pathlib import Path

from native_matrix import Oracle, setup

# First direct component only. Guides, mines and electrical strikes are
# covered separately. Armor SS before change, Turtle SS before splitting.
DIVISORS = {
    1: (1, 2, 1), 2: (4, 6, 8), 3: (1, 1, 1), 4: (1, 2, 1),
    5: (1, 3), 6: (1, 4, 1), 7: (3,), 9: (1, 1), 11: (1, 1, 1),
    12: (1, 2, 1), 13: (1, 4, 1), 14: (1, 4), 16: (1,),
}


def compare(oracle, rows):
    counts = Counter()
    differences = Counter()
    samples = set()
    for row in rows:
        shooter, weapon = int(row["shooter"]), int(row["weapon"])
        if row["weather"] not in ("neutral", "force") or weapon >= len(DIVISORS.get(shooter, ())):
            continue
        divisor = DIVISORS[shooter][weapon]
        shot = oracle.initialize(shooter, weapon, int(row["attack"]), divisor)
        target = oracle.body(int(row["target"]), int(row["defense"]))
        hit = oracle.hit(shot, target, int(row["shell_force"]), int(row["dx"]), int(row["dy"]))
        # The Mage EMP consumes shield separately before the blast.
        actual = int(row["reported"])
        if (shooter, weapon) == (1, 2):
            actual -= int(row["shield_lost"])
        key = (shooter, weapon, row["target"], row["weather"], row["sample"], row["attack"], row["defense"])
        if key in samples:
            raise ValueError(f"Duplicate impact sample: {key}")
        samples.add(key)
        counts[shooter, weapon] += 1
        if max(0, hit[11]) != actual:
            differences[shooter, weapon] += 1
            if differences[shooter, weapon] == 1:
                print("First difference", hit, row)
    expected = {(s, w) for s, slots in DIVISORS.items() for w in range(len(slots))}
    if set(counts) != expected or set(counts.values()) != {16 * 2 * (4 + 48)}:
        raise ValueError(f"Incomplete impact matrix: {counts}")
    print(f"Direct shots: {len(counts)} | cases: {counts.total()} | differences: {differences.total()}")
    return differences


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("client_dir", type=Path)
    parser.add_argument("impacts", type=Path)
    args = parser.parse_args()
    with args.impacts.open(newline="") as source:
        raise SystemExit(int(bool(compare(Oracle(*setup(args.client_dir)), csv.DictReader(source)))))

"""Regression tests for ADR-187 optimizations in scripts/gunbound_xfs.py."""
import os
from pathlib import Path
import struct
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import gunbound_xfs as xfs


def reference_decode(data: bytes, size: int) -> bytes:
    """Unoptimized bit-by-bit reference decoder mirroring the original LZHUF loop."""
    decoder = xfs.LZHUF(data)
    out = bytearray()
    while len(out) < size:
        c = decoder.son[xfs.R]
        while c < xfs.T:
            c = decoder.son[c + decoder.bit()]
        c -= xfs.T
        decoder._update(c)
        if c < 256:
            out.append(c)
            decoder.text[decoder.r] = c
            decoder.r = (decoder.r + 1) & (xfs.N - 1)
        else:
            i = decoder.byte()
            p = xfs.D_CODE[i] << 6
            for _ in range(xfs.D_LEN[i] - 2):
                i = (i << 1) + decoder.bit()
            i = (decoder.r - ((p | (i & 0x3F))) - 1) & (xfs.N - 1)
            for k in range(c - 255 + xfs.THRESHOLD):
                if len(out) >= size:
                    break
                v = decoder.text[(i + k) & (xfs.N - 1)]
                out.append(v)
                decoder.text[decoder.r] = v
                decoder.r = (decoder.r + 1) & (xfs.N - 1)
    return bytes(out)


class GunboundXfsPerfTests(unittest.TestCase):
    def test_lzhuf_optimized_decode_matches_bit_reference(self):
        # Deterministic pseudo-random compressed payloads exercise literals,
        # back-references, tree updates and reconst paths identically.
        for seed in (0x12, 0x5A, 0xA5, 0xFF):
            payload = bytes(((i * 73 + seed * 19) ^ (i >> 2)) & 0xFF for i in range(512))
            for size in (64, 512, 4096):
                self.assertEqual(
                    xfs.lzhuf(payload, size),
                    reference_decode(payload, size),
                    f'seed={seed} size={size}',
                )

    def test_read_toc_caches_by_stat_and_returns_isolated_copies(self):
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / 'sample.xfs'
            archive.write_bytes(b'\x00' * 16 + struct.pack('<I', 0))
            calls = []

            def fake_lzhuf(_data, size):
                calls.append(size)
                if size == 0x40:
                    return b'XFS2\x00\x00\x00\x00' + struct.pack('<I', 1) + b'\x00' * (0x40 - 12)
                rec = bytearray(128)
                rec[:8] = b'a.img\x00\x00\x00'
                struct.pack_into('<IIII', rec, 0x70, 1, 0, 10, 10)
                return bytes(rec) + b'\x00' * (0x20000 - 128)

            xfs._TOC_CACHE.clear()
            original_lzhuf = xfs.lzhuf
            try:
                xfs.lzhuf = fake_lzhuf
                first = xfs.read_toc(str(archive))
                self.assertEqual(len(calls), 2)
                self.assertEqual(first, [{'name': 'a.img', 'mode': 1, 'offset': 0, 'size': 10}])
                first[0]['name'] = 'mutated'
                second = xfs.read_toc(str(archive))
                self.assertEqual(len(calls), 2, 'unchanged archive should hit TOC cache')
                self.assertEqual(second[0]['name'], 'a.img', 'cache entries must stay isolated')
                # Mutating mtime/size must invalidate the cached TOC.
                archive.write_bytes(b'\x00' * 20 + struct.pack('<I', 0))
                st = archive.stat()
                os.utime(archive, ns=(st.st_atime_ns, st.st_mtime_ns + 1_000_000))
                third = xfs.read_toc(str(archive))
                self.assertEqual(len(calls), 4, 'modified archive must bypass stale TOC cache')
                self.assertEqual(third[0]['name'], 'a.img')
            finally:
                xfs.lzhuf = original_lzhuf
                xfs._TOC_CACHE.clear()


if __name__ == '__main__':
    unittest.main()

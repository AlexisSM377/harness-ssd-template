"""Medidas de admisión sin depender de la máquina que ejecuta las pruebas."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'template/lib/harness'))
import capacity


class CapacityTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.proc = Path(tmp.name) / 'proc'
        self.root = Path(tmp.name) / 'group'
        self.leaf = self.root / 'team' / 'build'
        self.leaf.mkdir(parents=True)
        (self.proc / 'self').mkdir(parents=True)
        (self.proc / 'meminfo').write_text('MemAvailable:  1048576 kB\n')
        (self.proc / 'self/cgroup').write_text('0::/team/build\n')
        (self.root / 'cgroup.controllers').touch()

    def linux(self):
        return capacity._linux(8, self.proc, self.root)

    def test_ancestor_limits(self):
        (self.leaf / 'cpu.max').write_text('max 100000')
        (self.leaf.parent / 'cpu.max').write_text('250000 100000')
        (self.root / 'memory.max').write_text(str(768 * capacity.MIB))
        (self.root / 'memory.current').write_text(str(512 * capacity.MIB))
        self.assertEqual(self.linux(), (2, 256))
        (self.leaf / 'cpu.max').write_text('50000 100000')
        (self.leaf / 'memory.max').write_text('100')
        (self.leaf / 'memory.current').write_text('101')
        self.assertEqual(self.linux(), (1, 0))

    def test_incomplete_and_unknown(self):
        (self.leaf / 'cpu.max').write_text('5 0')
        (self.leaf / 'memory.max').write_text('1024')
        self.assertEqual(self.linux(), (8, 1024))
        (self.proc / 'meminfo').unlink()
        self.assertEqual(self.linux(), (8, None))

    def test_visible_root_only(self):
        (self.proc / 'self/cgroup').write_text('0::/../proc\n')
        (self.proc / 'cpu.max').write_text('1 1')
        (self.root / 'cpu.max').write_text('4 1')
        self.assertEqual(self.linux(), (4, 1024))

    def test_affinity_and_unknown_cpu(self):
        with patch.object(sys, 'platform', 'other'), patch.object(capacity.os, 'cpu_count', return_value=12), \
                patch.object(capacity.os, 'sched_getaffinity', create=True, return_value={2, 6}):
            self.assertEqual(capacity.capacity(), (2, None))
        with patch.object(sys, 'platform', 'other'), patch.object(capacity.os, 'cpu_count', return_value=None), \
                patch.object(capacity.os, 'sched_getaffinity', create=True, side_effect=OSError):
            self.assertEqual(capacity.capacity(), (1, None))

    def test_mac(self):
        stats = ('Mach Virtual Memory Statistics: (page size of 16384 bytes)\n'
                 'Pages free: 64.\nPages inactive: 128.\nPages speculative: 64.\n')
        with patch.object(sys, 'platform', 'darwin'), patch.object(capacity.os, 'cpu_count', return_value=None), \
                patch.object(capacity.os, 'sched_getaffinity', create=True, side_effect=OSError), \
                patch.object(capacity, '_query', side_effect=['4', stats, 'bad input']):
            self.assertEqual(capacity.capacity(), (4, 3))
            self.assertIsNone(capacity._mac_ram())


if __name__ == '__main__':
    unittest.main()

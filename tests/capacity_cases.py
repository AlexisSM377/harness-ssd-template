"""Medidas de admisión sin depender de la máquina que ejecuta las pruebas."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'template/lib/harness'))
import capacity
import workload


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


class AutoTests(unittest.TestCase):
    def measure(self, cpus=12, ram=16384, free=32768, load=0, running=None, managed=0, **env):
        with patch.dict(workload.os.environ, env, clear=True), \
                patch.object(workload, 'capacity', return_value=(cpus, ram)), \
                patch.object(workload.os, 'getloadavg', return_value=(load, 0, 0)), \
                patch.object(workload, 'running', return_value=load if running is None else running), \
                patch.object(workload.shutil, 'disk_usage') as usage:
            usage.return_value.free = free * capacity.MIB
            p = workload.policy(managed)
            p['reason'] = workload.pressure(p)
            return p

    def test_scaling_and_recovery(self):
        for inputs, expected in [
            ({}, ('performance', 2, 4)), ({'cpus': 8}, ('performance', 2, 3)),
            ({'cpus': 4}, ('balanced', 1, 2)), ({'cpus': 1}, ('eco', 1, 1)),
            ({'ram': 4096}, ('balanced', 1, 2)), ({'ram': 1800}, ('eco', 1, 1)),
            ({'free': 7000}, ('balanced', 1, 2)), ({'free': 3400}, ('eco', 1, 1)),
            ({'load': 6}, ('balanced', 1, 2)), ({'load': 16}, ('eco', 1, 1)),
            ({'HARNESS_RESOURCE_GROWTH_MIB': '16000'}, ('balanced', 1, 2)),
            ({}, ('performance', 2, 4)),
        ]:
            with self.subTest(inputs=inputs):
                p = self.measure(**inputs)
                self.assertEqual(p['profile'], 'auto')
                self.assertEqual((p['effective_profile'], p['slots'], p['jobs']), expected)
                self.assertFalse(p['reason'])

    def test_load_boundary_and_fixed_grant(self):
        # Con 4 CPU, superar el 65 % cambia la concesión.
        for profile, expected in [('auto', [2, 2, 1]), ('eco', [1, 1, 1])]:
            with self.subTest(profile=profile):
                jobs = [self.measure(cpus=4, load=load, HARNESS_RESOURCE_PROFILE=profile)['jobs']
                        for load in (2.59, 2.60, 2.61)]
                self.assertEqual(jobs, expected)

    def test_single_task_gets_free_cpus(self):
        for inputs, expected in [
            ({}, 10), ({'cpus': 16, 'ram': 32768}, 14), ({'cpus': 4}, 2), ({'cpus': 2}, 1), ({'cpus': 1}, 1),
            # La memoria limita antes que las CPU: 1 GiB por trabajo sobre la reserva.
            ({'ram': 7168}, 6), ({'ram': 1800}, 1),
            # Los programas ajenos al harness conservan sus CPU.
            ({'load': 4}, 6), ({'load': 16}, 1),
            ({'WORKER_JOBS': '3', 'HARNESS_WORKER': '1'}, 3), ({'RUST_TEST_THREADS': '5'}, 5),
            ({'HARNESS_RESOURCE_PROFILE': 'performance'}, 4), ({'HARNESS_RESOURCE_PROFILE': 'eco'}, 1),
        ]:
            with self.subTest(inputs=inputs):
                self.assertEqual(self.measure(**inputs)['alone'], expected)

    def test_finished_step_and_managed_load(self):
        # El paso anterior ya terminó: la media sigue alta, pero no hay nada en marcha.
        p = self.measure(load=12, running=0)
        self.assertEqual((p['effective_profile'], p['alone'], p['load_1m']), ('performance', 10, 12))
        # La carga de otra tarea del harness no degrada a la segunda. La ajena, sí.
        self.assertEqual(self.measure(load=10, managed=10)['effective_profile'], 'performance')
        self.assertEqual(self.measure(load=22, managed=10)['effective_profile'], 'eco')

    def test_reserves_and_overrides(self):
        for inputs in [dict(free=3071), dict(ram=1023), dict(ram=None), dict(ram=0),
                       dict(load=8, HARNESS_RESOURCE_LOAD_PERCENT='50')]:
            with self.subTest(inputs=inputs):
                self.assertTrue(self.measure(**inputs)['reason'])
        self.assertFalse(self.measure(free=2048, HARNESS_RESOURCE_GROWTH_MIB='0')['reason'])
        self.assertEqual(self.measure(ram=None, HARNESS_RESOURCE_RAM_MIB='0')['jobs'], 1)
        self.assertEqual(self.measure(HARNESS_WORKER='1')['jobs'], 4)
        self.assertEqual(self.measure(HARNESS_WORKER='1', WORKER_JOBS='2')['jobs'], 2)
        self.assertEqual(self.measure(HARNESS_WORKER='1', HARNESS_RESOURCE_PROFILE='balanced')['jobs'], 1)
        self.assertEqual(self.measure(CMAKE_BUILD_PARALLEL_LEVEL='1')['jobs'], 1)
        manual = self.measure(load=15, free=2048, HARNESS_RESOURCE_PROFILE='balanced')
        self.assertEqual((manual['slots'], manual['jobs'], manual['growth_mib']), (1, 2, 0))
        self.assertFalse(manual['reason'])

    def test_least_free_volume(self):
        from types import SimpleNamespace
        for key in ['TMPDIR', 'TEAM_CACHE_DIRS', 'HARNESS_GUARD_CACHES', 'HARNESS_RUN_DIR',
                    'HARNESS_SCCACHE_DIR']:
            with self.subTest(key=key), patch.dict(workload.os.environ,
                    {key: '/small', 'HARNESS_SCCACHE': '1'}, clear=True), \
                    patch.object(workload, 'capacity', return_value=(12, 16384)), \
                    patch.object(workload.os, 'getloadavg', return_value=(0, 0, 0)), \
                    patch.object(workload, 'running', return_value=0), \
                    patch.object(workload.shutil, 'disk_usage', side_effect=lambda path:
                                 SimpleNamespace(free=(3000 if path == '/small' else 32768) * capacity.MIB)):
                p = workload.policy()
                self.assertIn('disco', workload.pressure(p))
                self.assertEqual((p['disk_mib'], p['slots'], p['jobs']), (3000, 1, 1))


if __name__ == '__main__':
    unittest.main()

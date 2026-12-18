"""Ejecuta unittest y acredita únicamente los casos observados por el runner."""
import os
from pathlib import Path
import unittest


class Results(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.cases = []

    def addSuccess(self, test):
        super().addSuccess(test)
        self.cases.append((test.id(), ''))

    def addSkip(self, test, reason):
        super().addSkip(test, reason)
        self.cases.append((test.id(), ' # SKIP'))

    def addExpectedFailure(self, test, err):
        super().addExpectedFailure(test, err)
        self.cases.append((test.id(), ' # TODO'))


if __name__ == '__main__':
    report = Path(os.environ['HARNESS_TEST_REPORT'])
    runner = unittest.TextTestRunner(resultclass=Results)
    result = unittest.main(module=None, testRunner=runner, exit=False).result
    if not result.wasSuccessful() or len(result.cases) != result.testsRun or not result.testsRun:
        raise SystemExit(1)
    with report.open('x', encoding='utf8') as stream:
        print('TAP version 13', file=stream)
        print(f'1..{result.testsRun}', file=stream)
        for number, (case, marker) in enumerate(result.cases, 1):
            name = ' '.join(case.split()).replace('#', '_')
            print(f'ok {number} - {name}{marker}', file=stream)

import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path

from trip_review import main, review


class ReviewTests(unittest.TestCase):
    def test_recovered(self):
        result = review(dict(simulated=True, durationSeconds=90, vin="PRIVATE",
                             capture=dict(obdGapCount=1, gapStartSecond=30, gapEndSecond=70,
                                          longestOBDGapSeconds=40.25, lastOBDSecond=70,
                                          backgroundOBDSweeps=3, foregroundOBDSweeps=1,
                                          latitude=43.1111, provider="PRIVATE")))
        for value in ["Simulation", "40.25 / 30 / 70", "3 / 1", "trip end (s)  20", "had gaps"]:
            self.assertIn(value, result)
        for value in ["PRIVATE", "43.1111", "no positive evidence"]:
            self.assertNotIn(value, result)

    def test_legacy_and_phone(self):
        for capture in [{}, dict(fixes=25, backgroundFixes=20)]:
            result = review(dict(simulated=False, durationSeconds=50, capture=capture,
                                 gpsSpeedSeconds=40, routeStatus="disabled"))
            self.assertIn("unknown / 40", result)
            self.assertIn("no positive evidence", result)
            self.assertIn("recording was off", result)

    def test_invalid_input(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "PRIVATE.json"
            for data in ["PRIVATE", "[]", "{}", *[
                    json.dumps(dict(simulated=False, durationSeconds=5, capture=dict(fixes=x)))
                    for x in ["PRIVATE", -1, True, 1.5, 10**12]]]:
                path.write_text(data)
                output = io.StringIO()
                with contextlib.redirect_stderr(output), contextlib.redirect_stdout(output):
                    self.assertEqual(main([path]), 1)
                self.assertNotIn("PRIVATE", output.getvalue())

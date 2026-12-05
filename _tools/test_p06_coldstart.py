"""Cold measurements must retain late startup stalls and distinguish missing timers."""
import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_p06_vs_perf import summarize_cold


class ColdStartupSummaryTests(unittest.TestCase):
    def sample(self):
        return {'initial_frames': [[8000]], 'first_board_row': [8000, 20, 30, 0, 0],
                'signed_scene_frames': [[8000]] * 16 + [[121000]],
                'load_begin_usec': 0, 'load_end_usec': 1000, 'instantiate_end_usec': 2000,
                'ready_begin_usec': 2000, 'ready_end_usec': 3000}

    def test_stall_after_first_sixteen_frames_remains_in_cold_peak(self):
        report = summarize_cold(self.sample(), None)
        self.assertEqual(report['first_signed_board_interval_ms'], 8)
        self.assertEqual(max(report['first_16_signed_scene_intervals_ms']), 8)
        self.assertEqual(report['worst_startup_scene_interval_ms'], 121)
        self.assertEqual(len(report['all_startup_scene_intervals_ms']), 17)

    def test_missing_render_timer_is_unknown_instead_of_zero(self):
        self.assertIsNone(summarize_cold(self.sample(), None)['render_sync_peak_ms'])
        cold = self.sample()
        cold['render_sync_usec'] = [1200, 5000, 1800]
        self.assertEqual(summarize_cold(cold, None)['render_sync_peak_ms'], 5)


if __name__ == '__main__':
    unittest.main()

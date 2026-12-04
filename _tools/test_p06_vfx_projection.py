"""Read-only support receipts must reach VFX without guessing from HP changes."""
from copy import deepcopy
from importlib import import_module
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / '原型/P06_首章/sidecar'
VENDOR = ROOT / 'local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5/vendor/原型/火种计划_远征灰盒'


class SupportVfxProjectionTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.enterClassContext(patch.dict(sys.modules))
        cls.enterClassContext(patch.object(sys, 'path', [str(SIDECAR), str(VENDOR), *sys.path]))
        cls.view = import_module('slice_view')

    def game(self, events):
        actor = dict(kind='H03', id='HERO-H03', side='player', hp=9, stats={'hp': 20})
        battle = dict(battle_id='support-test', encounter_id='BATTLE-ROOT',
                      tick=8, actors=[actor], events=events)
        return SimpleNamespace(s={'battle': battle})

    def test_native_healing_and_general_private_shields_keep_exact_receipts(self):
        events = [dict(event_id=11, type='heal', tick=8, actor='HERO-H03',
                       target='HERO-H03', move='H03-A', amount=10, effective=7),
                  dict(event_id=12, type='private_shield', tick=8, actor='HERO-H03',
                       move='SB-C11', amount=6, expires=12)]
        game = self.game(events)
        before = deepcopy(game.s)
        projected = self.view.battle_view(game)
        self.assertEqual(projected['events'], events)
        self.assertEqual(projected['impacts']['HERO-H03']['healed'], 7)
        self.assertEqual(game.s, before)

    def test_current_tick_zero_heal_is_not_fabricated_as_effective_healing(self):
        zero = dict(event_id=13, type='heal', tick=8, actor='HERO-H03',
                    target='HERO-H03', move='H03-B', amount=10, effective=0)
        stale = dict(zero, event_id=10, tick=7, effective=8)
        unrelated = dict(event_id=14, type='internal-test', tick=8, actor='HERO-H03')
        projected = self.view.battle_view(self.game([stale, zero, unrelated]))
        self.assertEqual(projected['events'], [zero])
        self.assertEqual(projected['events'][0]['effective'], 0)
        self.assertNotIn('healed', projected['impacts'].get('HERO-H03', {}))

    def test_completed_town_history_does_not_reemit_support_events(self):
        event = dict(event_id=11, type='heal', tick=8, actor='HERO-H03',
                     target='HERO-H03', move='H03-A', amount=10, effective=7)
        game = self.game([event])
        battle = game.s['battle']
        game.s = dict(battle=None, phase='TOWN', battle_reports=[],
                      completed_history=[{'battle_reports': [battle]}])
        before = deepcopy(game.s)
        projected = self.view.battle_view(game)
        self.assertEqual(projected['events'], [])
        self.assertEqual(game.s, before)


if __name__ == '__main__':
    unittest.main()

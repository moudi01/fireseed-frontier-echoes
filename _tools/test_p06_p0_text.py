"""Regression checks for combat names and terminal battle captions."""

from copy import deepcopy
from importlib import import_module
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
SIDECAR = ROOT / '原型' / 'P06_首章' / 'sidecar'
FROZEN = ROOT / 'local' / 'p03_sol4_20261105' / 'dist' / 'p03-windows-x64-write-candidate5'
VENDOR = FROZEN / 'vendor' / '原型' / '火种计划_远征灰盒'


class P06PlayerTextTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.enterClassContext(patch.dict(sys.modules))
        cls.enterClassContext(patch.object(sys, 'path', [str(SIDECAR), str(VENDOR), *sys.path]))
        cls.finale_battle = import_module('finale_battle')
        cls.region_space = import_module('region_space')
        cls.slice_view = import_module('slice_view')

    def test_battle_badges_resolve_unnamed_frozen_actors(self):
        allies = [('H06', 'HERO-H06'), ('H08', 'HERO-H08'), ('M02', 'N-0001'),
                  ('M02', 'N-0012'), ('S01', 'INIT-S01-A'), ('S01', 'INIT-S01-B'),
                  ('PET-H04', 'COMPANION-H04')]
        actors = [dict(kind=kind, id=member, side='player', hp=9, stats={'hp': 9})
                  for kind, member in allies]
        battle = dict(battle_id='test:DEMON', encounter_id='BATTLE-DEMON', actors=actors,
                      tick=0, events=[])
        game = SimpleNamespace(s={'battle': battle})
        snapshot = self.slice_view.battle_view(game)
        self.assertEqual([actor['badge'] for actor in snapshot['actors']],
                         ['赛琳', '陶岑', '药师1', '药师12', '盾A', '盾B', '灰鬃犬'])
        self.assertEqual(snapshot['actors'][0]['display_name'], '赛琳')
        self.assertEqual(snapshot['actors'][-1]['display_name'], '灰鬃犬')
        self.assertTrue(all('name' not in actor for actor in actors))

    def test_live_finale_hud_uses_route_clock_and_actual_executor(self):
        channel = dict(progress=0, executor=None)
        live = dict(route='A', stage='DEMON', remaining=None, duration=24, executor='HERO-H06',
                    channel=channel, channel_ticks=2)
        run = dict(route='A', agla_carried=False, stage='DEMON', reports=[])
        state = dict(phase='BATTLE', finale=dict(ending=None, run=run), campaign={'facts': {}},
                     battle={'finale': live}, party=[])
        game = SimpleNamespace(s=state)
        demon = self.slice_view.finale_view(game)['battle_caption']
        self.assertIn('出战的人类全部失去战斗能力', demon)
        self.assertNotIn('即C', demon)

        live['stage'] = run['stage'] = 'ADMIN'
        self.assertEqual(self.slice_view.finale_view(game)['battle_caption'],
                         '击败管理员及护卫。\n格式化未启动')
        live['remaining'] = 0
        self.assertIn('格式化倒计时 · 0 拍', self.slice_view.finale_view(game)['battle_caption'])

        live['route'] = run['route'] = 'B'
        live['remaining'] = 23
        channel.update(progress=1, executor='HERO-H08')
        admin = self.slice_view.finale_view(game)
        self.assertIn('格式化倒计时 · 23 拍 · 接入 1/2', admin['battle_caption'])
        self.assertIn('执行者：陶岑', admin['battle_caption'])
        self.assertIn('同一名人类队员', admin['battle_caption'])
        self.assertIn('相邻格接入', admin['battle_caption'])
        self.assertNotIn('HERO-', admin['battle_caption'])

    def test_cold_replay_projects_saved_receipt_without_rewriting_it(self):
        live = dict(route='B', stage='ADMIN', started=None, remaining=None,
                    executor='HERO-H06', channel={'progress': 0}, channel_ticks=2)
        raw = self.finale_battle.describe({'finale': live})
        record = dict(id='finale-1', title='终局现场记录', status='READING', day=12,
                      cursor=0, proof={'command': 'finale fight CONFIRM'},
                      lines=[dict(id='receipt', speaker='行程记录', text=raw)])
        narrative = dict(enabled=True, active=record['id'], records={record['id']: record},
                         order=[record['id']])
        state = dict(phase='FINISHED', finale={'ending': True}, narrative=narrative)
        saved = deepcopy(state)
        with patch.object(self.slice_view, 'make_view', return_value={'party': []}), \
                patch.object(self.region_space, 'public', return_value=None):
            projected = self.slice_view.make_presentation(SimpleNamespace(s=state), {}, None)
        text = projected['active']['line']['text']
        self.assertIn('格式化未启动 · 接入 0/2', text)
        self.assertIn('执行者：赛琳', text)
        self.assertNotIn('HERO-H06', text)
        self.assertNotIn('未启动拍', text)
        self.assertEqual(projected['history'][0]['id'], record['id'])
        self.assertEqual(state, saved)


if __name__ == '__main__':
    unittest.main()

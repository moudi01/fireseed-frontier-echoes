"""Test the execute contract generated from the accepted P03 bundle.

The jsonschema dependency is only needed in the development test environment.
"""

from collections import Counter
from importlib import import_module
import json
from pathlib import Path
import runpy
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from jsonschema import Draft202012Validator


PROJECT = Path(__file__).resolve().parents[1]
MEMBER = 'INIT-S01-A'
OTHER_MEMBER = 'INIT-S02-A'

# Each pair exercises accepted and rejected arguments without consulting the generator.
COMMAND_CASES = {
    'agla': (['craft', 'CONFIRM'], ['craft', 'CANCEL']),
    'book': (['choice', 'ST-303', 'SB-T01', 'CONFIRM'], ['choice', 'ST-304', 'SB-T01', 'CONFIRM']),
    'buy_supply': (['1'], ['2']),
    'camp': ([], ['CONFIRM']),
    'care': ([MEMBER], ['INIT S01-A']),
    'case': (['escort', MEMBER, 'CONFIRM'], ['escort', MEMBER, 'CANCEL']),
    'challenge': (['MG04'], ['MG05']),
    'choose': (['CLEANSE', 'EV36', 'JC-000001'], ['CLEANSE', 'EV36', 'JC-00001']),
    'clue': (['locate', 'MG03', 'CONFIRM'], ['locate', 'MG05', 'CONFIRM']),
    'craft': (['CO10'], ['CO11']),
    'deploy': ([MEMBER, 'on'], [MEMBER, 'toggle']),
    'deploy_at': ([MEMBER, '-123', '12', '5', OTHER_MEMBER], [MEMBER, '-123', '12', '6', OTHER_MEMBER]),
    'depart': (['CONFIRM'], ['CANCEL']),
    'dialogue': (['next'], ['previous']),
    'discard': (['CO12'], ['CO13']),
    'equip': ([MEMBER, 'EQ-000001'], [MEMBER, 'EF03']),
    'event': (['EV07', 'trade', 'EF08', 'CONFIRM'], ['EV07', 'trade', 'EF09', 'CONFIRM']),
    'facility': (['build', 'armory', '3', 'P06-BLD-1', 'CONFIRM'],
                 ['build', 'hospital', '3', 'P06-BLD-1', 'CONFIRM']),
    'fight': ([], ['CONFIRM']),
    'finale': (['place', MEMBER, '-99', '99'], ['place', MEMBER, '-100', '99']),
    'flee': (['CONFIRM'], ['CANCEL']),
    'heal': ([MEMBER], ['INIT/S01-A']),
    'interact': (['B_MATERIAL'], ['B-MATERIAL']),
    'level_up': ([MEMBER], [MEMBER, '2']),
    'maintain': (['CONFIRM'], ['CANCEL']),
    'medical': ([], [MEMBER]),
    'medicine': (['return', 'CONFIRM'], ['load', 'CONFIRM']),
    'memory': (['evidence', 'MG01-W1'], ['evidence', 'MG01-W2']),
    'move': (['B_SUPPORT'], ['B-SUPPORT']),
    'next': (['RG08', 'CONFIRM'], ['RG09', 'CONFIRM']),
    'outfit': (['targets', 'M1,M2,M3'], ['targets', 'M1,M2,M3,M4']),
    'pack_medical': (['3'], ['4']),
    'place': ([MEMBER, '-999', '999', '5'], [MEMBER, '-1000', '999', '5']),
    'plan': (['PL01', 'PL02', 'PL05'], ['PL01', 'PL02', 'PL01']),
    'quest': (['report', 'MG01', 'CONFIRM'], ['report', 'MG05', 'CONFIRM']),
    'recover': (['start', 'MG04', 'CONFIRM'], ['start', 'MG01', 'CAP-0001', 'CONFIRM']),
    'recruit': (['M04'], ['M05']),
    'remember': (['MG04'], ['MG05']),
    'rescue': (['investigate', 'start', 'CAP-0001', 'CONFIRM'], ['investigate', 'start', 'CAP-001', 'CONFIRM']),
    'research': (['analyze', 'CONFIRM'], ['analyze']),
    'rest': (['CONFIRM'], ['CANCEL']),
    'retreat': ([], ['CONFIRM']),
    'return': (['CONFIRM'], ['CANCEL']),
    'route': (['R09'], ['R10']),
    'service': (['training', f'{MEMBER}:1', 'P06-SVC-1', 'CONFIRM'],
                ['training', f'{MEMBER}:2', 'P06-SVC-1', 'CONFIRM']),
    'squad': ([MEMBER, 'off'], [MEMBER, 'reserve']),
    'stance': ([MEMBER, 'flank'], [MEMBER, 'rush']),
    'stash': (['CO01'], ['CO00']),
    'station': ([], [MEMBER]),
    'step': ([], ['1']),
    'summon': (['P06-ST104-1', 'CONFIRM'], ['P06-ST303-1', 'CONFIRM']),
    'supply': (['commission', 'MAT-IRON'], ['commission', 'MAT-WOOD']),
    'take': (['CO11'], ['CO13']),
    'thread': (['assemble', 'EV03,EV07,EV09', 'CONFIRM'], ['assemble', 'EV03,EV07', 'CONFIRM']),
    'town': ([], ['CONFIRM']),
    'tutorial': (['cache', 'EF05'], ['cache', 'EF06']),
    'unequip': ([MEMBER, 'armor'], [MEMBER, 'helmet']),
    'use': (['CO01', f'{MEMBER},{OTHER_MEMBER}'], ['CO11', MEMBER]),
    'walkto': (['-999', '0'], ['-1000', '0']),
    'water': (['load', 'CONFIRM'], ['load', 'CANCEL']),
}


class SidecarProtocolTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        staging = runpy.run_path(str(PROJECT / 'sidecar' / 'stage.py'))
        temp = cls.enterClassContext(TemporaryDirectory(prefix='p06-protocol-test-'))
        output = Path(temp) / 'sidecar'
        staging['stage'](staging['DEFAULT_SOURCE'], output)
        cls.schema = json.loads((output / 'protocol.schema.json').read_bytes())
        Draft202012Validator.check_schema(cls.schema)
        cls.validator = Draft202012Validator(cls.schema)

        # Keep the staged imports and their search paths scoped to this test class.
        cls.enterClassContext(patch.dict(sys.modules))
        cls.enterClassContext(patch.object(sys, 'path', list(sys.path)))
        cls.enterClassContext(patch.object(sys, 'dont_write_bytecode', True))
        cls.service = runpy.run_path(str(output / 'protocol_service.py'))
        cls.vendor = output / 'vendor' / '原型' / '火种计划_远征灰盒'

    def assert_request(self, command, args, accepted):
        request = {
            'protocol_version': 1,
            'op': 'execute',
            'request_id': 'protocol-test',
            'expected_version': 0,
            'command': command,
            'args': args,
        }
        request = self.service['decode_json'](json.dumps(request, ensure_ascii=False).encode('utf-8'))
        try:
            self.service['validate_request'](request)
        except ValueError:
            runtime_accepted = False
        else:
            runtime_accepted = True
        self.assertEqual({'schema': self.validator.is_valid(request), 'runtime': runtime_accepted},
                         {'schema': accepted, 'runtime': accepted})

    def test_command_inventory_and_unique_argument_rules(self):
        self.assertEqual(self.schema['$schema'], 'https://json-schema.org/draft/2020-12/schema')
        self.assertEqual(len(COMMAND_CASES), 60)
        expected = Counter(COMMAND_CASES.keys())
        self.assertEqual(Counter(self.schema['properties']['command']['enum']), expected)
        self.assertEqual(set(self.service['COMMANDS']), set(expected))
        commands = []
        for branch in self.schema['allOf']:
            predicate = branch.get('if', {}).get('properties', {}).get('command')
            if predicate is not None:
                command = predicate['const']
                with self.subTest(command=command):
                    self.assertTrue(branch['then']['properties']['args'])
                commands.append(command)
        self.assertEqual(Counter(commands), expected)

    def test_every_command_accepts_and_rejects_arguments(self):
        for command, (valid, invalid) in COMMAND_CASES.items():
            for args, accepted in ((valid, True), (invalid, False)):
                with self.subTest(command=command, args=args):
                    self.assert_request(command, args, accepted)
        self.assert_request('unknown-command', [], False)

    def test_research_actions(self):
        for action in ('analyze', 'test', 'deliver'):
            with self.subTest(action=action):
                self.assert_request('research', [action, 'CONFIRM'], True)
                self.assert_request('research', [action, 'CANCEL'], False)
                self.assert_request('research', [action, MEMBER, 'CONFIRM'], False)
        for member, accepted in ((MEMBER, True), ('A', True), ('A' * 80, True), ('', False),
                                 ('A' * 81, False), ('队员', False), ('A\n', False)):
            with self.subTest(member=member):
                self.assert_request('research', ['correlate', member, 'CONFIRM'], accepted)
        self.assert_request('research', ['correlate', 'CONFIRM'], False)
        self.assert_request('research', ['correlate', MEMBER, 'CANCEL'], False)

    def test_book_choice_st303(self):
        for book, confirmation, accepted in (('SB-T01', 'CONFIRM', True), ('SB-T01', 'CANCEL', False),
                                             ('SB-t01', 'CONFIRM', False), ('SB-T01\n', 'CONFIRM', False)):
            with self.subTest(book=book, confirmation=confirmation):
                self.assert_request('book', ['choice', 'ST-303', book, confirmation], accepted)
        self.assert_request('book', ['choice', 'ST-303', 'SB-T01'], False)

    def test_deploy_and_place_member_id(self):
        for command, tail in (('deploy', ['off']), ('place', ['0', '-1', '2'])):
            for member, accepted in (('A', True), ('X' * 78 + '_-', True), ('', False), ('X' * 81, False),
                                     ('A B', False), ('A/B', False), ('队员', False), ('A\n', False)):
                with self.subTest(command=command, member=member):
                    self.assert_request(command, [member, *tail], accepted)

    def test_unicode_decimal_digits_and_string_end(self):
        samples = (
            ('Arabic-Indic and fullwidth digits', '١２', True),
            ('supplementary-plane and Devanagari digits', '𝟐६', True),
            ('superscript digit', '²2', False),
            ('Roman numeral', 'Ⅳ2', False),
            ('trailing newline', '12\n', False),
        )
        for case, digits, accepted in samples:
            for command, args in (('walkto', [f'-{digits}', '0']),
                                  ('place', [MEMBER, f'-{digits}', '0', '2']),
                                  ('plan', [f'PL{digits}'])):
                with self.subTest(command=command, case=case):
                    self.assert_request(command, args, accepted)

    def test_book_queue_and_equip_boundaries(self):
        moves = [f'H01-{number}' for number in range(1, 19)]
        for items, accepted in (([], False), (moves[:1], True), (moves, True), (moves + ['H01-19'], False),
                                ([moves[0], moves[0]], False), (moves[:-1] + [moves[0]], False),
                                (['h01-a'], False), (['H01-A\n'], False)):
            with self.subTest(items=items):
                self.assert_request('book', ['queue', MEMBER, *items], accepted)
        self.assert_request('book', ['queue', 'queue', 'H01-A'], False)
        self.assert_request('book', ['queue', 'H01-A', 'H01-A'], False)
        self.assert_request('book', ['equip', MEMBER, 'SB-T01', 'SB-T02'], True)
        self.assert_request('book', ['equip', MEMBER, 'SB-T01', 'SB-T01'], False)
        self.assert_request('book', ['equip', MEMBER, 'SB-T01', 'SB-T02', 'SB-T03'], False)
        self.assert_request('book', ['equip', 'equip', 'SB-T01', 'SB-T02'], False)
        self.assert_request('book', ['equip', 'SB-T01', 'SB-T01', 'SB-T02'], False)
        self.assert_request('book', ['equip', 'equip', 'SB-T01'], True)
        self.assert_request('book', ['equip', 'SB-T01', 'SB-T01'], True)
        self.assert_request('book', ['equip', 'clear', 'clear'], True)

    def test_facility_order_id_characters_and_length(self):
        for order_id, accepted in (('工单-Ⅲ_1', True), ('1' * 64, True), ('1' * 65, False),
                                   ('', False), ('P06.BLD.1', False), ('订单\n', False)):
            with self.subTest(order_id=order_id):
                self.assert_request('facility', ['pause', order_id, 'CONFIRM'], accepted)

    def test_site_type_in_tutorial_presentation(self):
        seed = PROJECT / 'playtest_seeds' / 'scouting-exit.json'
        with patch.object(sys, 'path', [str(self.vendor), *sys.path]):
            deployment = import_module('deployment')
            region_space = import_module('region_space')
            public = region_space.public
            game = deployment.DeploymentGame.from_state(json.loads(seed.read_bytes()))

            def public_with_conflicting_types(game):
                view = public(game)
                combat = next(obj for obj in view['objects'] if obj['id'] == 'A')
                combat['site_type'] = 'supply'
                view['objects'].append({'id': 'A:bell1', 'site': 'A', 'kind': 'bell', 'command': 'rub 1',
                                        'position': combat['position'], 'site_type': 'combat'})
                return view

            with patch.object(region_space, 'public', side_effect=public_with_conflicting_types):
                presentation = self.service['make_presentation'](game, {'entries': {}}, None)

        expected = {'I': 'portal', 'A': 'combat', 'B_SUPPORT': 'support', 'B_MATERIAL': 'supply',
                    'C': 'rest', 'D': 'observe', 'G': 'combat', 'X': 'portal'}
        route = presentation['slice']['route']['site_meta']
        self.assertEqual({site: meta['site_type'] for site, meta in route.items()}, expected)
        objects = presentation['map']['objects']
        self.assertEqual({obj['id']: obj['site_type'] for obj in objects}, {**expected, 'A:bell1': 'observe'})


if __name__ == '__main__':
    unittest.main()

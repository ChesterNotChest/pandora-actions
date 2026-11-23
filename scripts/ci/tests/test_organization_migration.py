"""Preflight equivalence classes: ambiguity, explicit choices and identity preservation."""
import importlib.util
from pathlib import Path
import unittest

spec=importlib.util.spec_from_file_location("organization_migration",Path(__file__).resolve().parents[3]/"pandora_server/scripts/legacy-affiliation-preflight.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
raw_plan = m.plan
def decided_plan(*args):
    decisions = {k: dict(v, decided_by='fixture', decided_at='2026-11-22T00:00:00Z', note='Explicit fixture decision') for k,v in args[-1].items()}
    return raw_plan(*args[:-1], decisions)

class MigrationGate(unittest.TestCase):
    def test_inactive_organization_slots_require_explicit_decision(self):
        for layer in ('department','team'):
            args=list(self.facts())
            if layer=='department': args[1][1].update(status='DISABLED',leader_id=1)
            else: args[2].append(dict(team_id=99,dept_id=10,leader_id=1,status='DISABLED'))
            rows,issues,_,ready=decided_plan(*args,{})
            self.assertFalse(ready);self.assertFalse(rows)
            self.assertIn('INACTIVE_ORGANIZATION_SLOT',issues[0]['reasons'])
            rows,_,_,ready=decided_plan(*args,{'USER:1':{'action':'USE_TEAM','id':11}})
            self.assertTrue(ready);self.assertIsNone(rows[0]['slot_id'])
    def test_manual_choice_requires_identity_timestamp_and_note(self):
        args=list(self.facts());args[3].append(dict(id=2,user_id=1,dept_id=20,status='ENABLED'))
        for choice in ({'action':'CLEAR'}, {'action':'CLEAR','decided_by':'operator','decided_at':'2026-11-22','note':'reviewed'}):
            with self.assertRaises(ValueError): raw_plan(*args, {'USER:1':choice})
    def test_explicit_block_overrides_unambiguous_source(self):
        self.assertFalse(decided_plan(*self.facts(), {'USER:1':{'action':'BLOCK'}})[3])
    def test_unknown_decision_is_not_silently_ignored(self):
        with self.assertRaises(ValueError): decided_plan(*self.facts(), {'USER:999':{'action':'CLEAR'}})
    def facts(self):
        return ([dict(user_id=1,position_name="员工",status="ENABLED")],
                [dict(dept_id=10,leader_id=None,status="ENABLED"),dict(dept_id=20,leader_id=None,status="ENABLED")],
                [dict(team_id=11,dept_id=10,leader_id=None,status="ENABLED")],
                [dict(id=1,user_id=1,dept_id=10,status="ENABLED")],
                [dict(id=1,user_id=1,team_id=11,disabled=False)],[])
    def test_migrationGate_empty(self):
        self.assertEqual(decided_plan([],[],[],[],[],[],{}),([],[],[],True))
    def test_migrationGate_single(self):
        rows,issues,tasks,ready=decided_plan(*self.facts(),{})
        self.assertTrue(ready);self.assertFalse(issues)
        self.assertEqual((rows[0]['department_id'],rows[0]['team_id']),(10,11))
    def test_migrationGate_multiple_requires_decision(self):
        args=list(self.facts());args[3].append(dict(id=2,user_id=1,dept_id=20,status='ENABLED'))
        rows,issues,_,ready=decided_plan(*args,{})
        self.assertFalse(ready);self.assertFalse(rows);self.assertIn('MULTIPLE_DEPARTMENTS',issues[0]['reasons'])
        rows,_,_,ready=decided_plan(*args,{'USER:1':{'action':'USE_TEAM','id':11}})
        self.assertTrue(ready);self.assertEqual(rows[0]['department_id'],10)
    def test_migrationGate_block(self):
        args=list(self.facts());args[0][0]['position_name']='部门老总'
        self.assertFalse(decided_plan(*args,{'USER:1':{'action':'BLOCK'}})[3])
    def test_migrationGate_clear_does_not_keep_appointment(self):
        args=list(self.facts());args[1][0]['leader_id']=1
        rows,_,_,ready=decided_plan(*args,{'USER:1':{'action':'CLEAR'}})
        self.assertTrue(ready);self.assertEqual(rows[0]['position_name'],'员工');self.assertIsNone(rows[0]['slot_id'])
    def test_migrationGate_top_requires_clear(self):
        args=list(self.facts());args[0][0]['position_name']='管理员'
        self.assertFalse(decided_plan(*args,{})[3])
        rows,_,_,ready=decided_plan(*args,{'USER:1':{'action':'CLEAR'}})
        self.assertTrue(ready);self.assertEqual(rows[0]['position_name'],'管理员')
        with self.assertRaises(ValueError):decided_plan(*args,{'USER:1':{'action':'USE_DEPARTMENT','id':10}})
    def test_migrationGate_department_mismatch(self):
        args=list(self.facts());args[3][0]['dept_id']=20
        self.assertFalse(decided_plan(*args,{})[3])
        self.assertTrue(decided_plan(*args,{'USER:1':{'action':'USE_TEAM','id':11}})[3])
    def test_migrationGate_departed_slot_removed(self):
        args=list(self.facts());args[0][0]['status']='DISABLED';args[2][0]['leader_id']=1
        self.assertFalse(decided_plan(*args,{})[3])
        rows,_,_,ready=decided_plan(*args,{'USER:1':{'action':'USE_TEAM','id':11}})
        self.assertTrue(ready);self.assertIsNone(rows[0]['slot_id']);self.assertEqual(rows[0]['department_id'],10)
    def test_migrationGate_task_pool_needs_department(self):
        args=list(self.facts());args[3]=[];args[4]=[];args[5]=[dict(task_id=7,creator_id=1)]
        self.assertFalse(decided_plan(*args,{})[3])
        _,_,tasks,ready=decided_plan(*args,{'USER:1':{'action':'CLEAR'},'TASK:7':{'action':'USE_DEPARTMENT','id':10}})
        self.assertTrue(ready);self.assertEqual(tasks,[(7,10)])
    def test_migrationGate_orphan_is_not_silently_dropped(self):
        args=list(self.facts());args[4].append(dict(id=2,user_id=999,team_id=11,disabled=True))
        self.assertFalse(decided_plan(*args,{})[3])
    def test_migrationGate_two_decisions_cannot_claim_same_slot(self):
        args=list(self.facts());args[0].append(dict(user_id=2,position_name='团队长',status='ENABLED'));args[0][0]['position_name']='团队长'
        with self.assertRaises(ValueError):decided_plan(*args,{'USER:1':{'action':'USE_TEAM','id':11,'leader':True},'USER:2':{'action':'USE_TEAM','id':11,'leader':True}})

class ReleaseGate(unittest.TestCase):
    def test_missingTaskMigrationOrOldTaskDisabledBlocksDrop(self):
        root=Path(__file__).resolve().parents[3]
        migration=(root/'pandora_server/src/db/migration/V52__retire_legacy_affiliations.java').read_text(encoding='utf-8')
        self.assertLess(migration.index("version IN ('49','50')"),migration.index('DROP TABLE IF EXISTS'))
        self.assertNotIn('delivery_active',migration)
        self.assertIn('retire task.disabled',migration)
    def test_offlinePreflightRunsBeforeMigrateAndApplication(self):
        source=(Path(__file__).resolve().parents[3]/'Jenkinsfile').read_text(encoding='utf-8')
        stop=source.index('docker stop pandora');baseline=source.index('PropertiesLauncher baseline');preflight=source.index('python /migration/legacy-affiliation-preflight.py');migrate=source.index('PropertiesLauncher migrate');application=source.index('docker run -d --init --name pandora')
        self.assertLess(stop,baseline);self.assertLess(baseline,preflight);self.assertLess(preflight,migrate);self.assertLess(migrate,application)
        self.assertIn('test -s',source[:stop]);self.assertIn('decisions.json',source[:stop])

if __name__=='__main__':unittest.main()

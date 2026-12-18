"""Narrow historical and segmented mapping cases for the audit."""
import copy
import unittest

import verify as V


class TraceabilityExceptionsTest(unittest.TestCase):
    def test_retired_story_cannot_claim_current_coverage(self):
        story = {
            "key": "task.story.source-derivation",
            "name": "任务来源分类已退役",
            "description": "任务来源分类已退役",
            "summary": "历史工作项：旧任务来源分类已清退，不再作为任务合同。",
            "retired": True,
            "sources": [{"spec": "backend--task", "requirements": []}],
            "acceptance": [], "dependencies": [], "pending_questions": [],
        }
        self.assertTrue(V.is_registered_retired_story("task", story))
        audit = V.Audit(specs={"backend--task": {}})
        record = {"stories": 0, "story_keys": [], "acceptance": 0,
                  "source_specs": {}, "dep_missing_labels": {},
                  "pending_story_level": []}
        V.check_story(audit, "task", record, story, "story")
        self.assertFalse([x for x in audit.issues if x.severity == "FAIL"])
        self.assertEqual(audit.coverage, {})
        for field, value in [("key", "task.story.other"), ("retired", False),
                             ("summary", "无退役说明"),
                             ("sources", [{"spec": "backend--task", "requirements": ["现行要求"]}]),
                             ("acceptance", ["伪造验收"])]:
            changed = copy.deepcopy(story)
            changed[field] = value
            self.assertFalse(V.is_registered_retired_story("task", changed), field)

        audit.drafts["task"] = {"parse_ok": True, "json": {"epic": {
            "features": [{"stories": [story]}]}}}
        manifest = {"items": [{"key": story["key"], "id": 71163464,
                               "retired": True, "sources": []}]}
        V.check_retired_manifest_consistency(audit, manifest)
        self.assertFalse([x for x in audit.issues if x.code == "retired_manifest_mismatch"])
        manifest["items"][0].pop("retired")
        V.check_retired_manifest_consistency(audit, manifest)
        self.assertTrue([x for x in audit.issues if x.code == "retired_manifest_mismatch"])

    def test_only_reviewed_department_and_team_segments_are_exempt(self):
        department = "user-department.story.query-and-tree"
        team = "user-team.story.key-query-tree"
        sources = {
            department: {("backend--user-department", "部门成员当前事实查询")},
            team: {("backend--user-team", "团队成员当前事实查询")},
        }
        args = ("frontend--admin-organization", "组织架构以树形结构呈现")
        self.assertTrue(V.reviewed_distinct_organization_segments(*args, department, team, sources))
        self.assertFalse(V.reviewed_distinct_organization_segments(*args, department, "other", sources))
        self.assertFalse(V.reviewed_distinct_organization_segments(args[0], "其他要求", department, team, sources))
        sources[team].clear()
        self.assertFalse(V.reviewed_distinct_organization_segments(*args, department, team, sources))


if __name__ == "__main__":
    unittest.main()

"""Repeatable repository-local task client contract guard.

This checks generated OpenAPI shapes and all non-generated Dart call sites.
It deliberately fails closed when a new task write call appears outside the
known adapter, so that its request body can be reviewed rather than guessed.
"""
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
SERVER = ROOT / "pandora_server/openapi.json"
CLIENT = ROOT / "pandora_actions/openapi/openapi.json"
LIB = ROOT / "pandora_actions/lib"
TASK_ADAPTER = "field/features/task_detail/api/task_detail_api_repository.dart"
TAG_ADAPTER = "field/features/annotations/api/annotation_api_repository.dart"


def check(condition, message):
    if not condition:
        raise AssertionError(message)


def calls(text, method):
    """Extract balanced invocations, retaining nested DTO constructors."""
    for match in re.finditer(r"\b" + re.escape(method) + r"\s*\(", text):
        start = match.end()
        depth = 1
        quote = None
        escape = False
        for i in range(start, len(text)):
            c = text[i]
            if quote:
                if escape:
                    escape = False
                elif c == "\\":
                    escape = True
                elif c == quote:
                    quote = None
            elif c in "'\"":
                quote = c
            elif c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    yield text[start:i]
                    break
        else:
            raise AssertionError(f"Unterminated {method} invocation")


server = json.loads(SERVER.read_text(encoding="utf-8"))
client = json.loads(CLIENT.read_text(encoding="utf-8"))
check(server == client, "server and client OpenAPI snapshots differ")
schemas = server["components"]["schemas"]
expected_shapes = {
    "TaskCreateRequest": {"allDay", "assigneeUserIds", "departmentId", "detail", "endTime", "initialTagIds", "name", "startTime"},
    "TaskEditRequest": {"allDay", "detail", "endTime", "name", "startTime"},
    "TaskAssigneesRequest": {"userIds"},
    "TaskReviewRequest": {"decision", "requestNotificationId"},
}
for name, fields in expected_shapes.items():
    check(set(schemas[name]["properties"]) == fields, f"unexpected {name} fields")
params = {p["name"] for p in server["paths"]["/api/tasks"]["get"]["parameters"]}
check({"creatorId", "responsibleUserId"} <= params and "eventType" not in params,
      "task list filters do not match the contract")

expected_writes = {
    "apiTasksPost": "TaskCreateRequest",
    "apiTasksTaskIdPut": "TaskEditRequest",
    "apiTasksTaskIdResubmitPost": "TaskEditRequest",
    "apiTasksTaskIdAssigneesPut": "TaskAssigneesRequest",
    "apiTasksTaskIdReviewPost": "TaskReviewRequest",
    "apiTasksTaskIdHandoverRequestsPost": "HandoverSubmission",
    "apiTasksTaskIdHandoverRequestsRequestIdReviewPost": "HandoverReview",
}
seen = {name: 0 for name in expected_writes}
other_writes = {"apiTasksTaskIdTerminatePost", "apiTasksTaskIdPinPut", "apiTasksAssignedPersonalTopPut"}
for file in LIB.rglob("*.dart"):
    relative = file.relative_to(LIB).as_posix()
    if "/generated/" in f"/{relative}":
        continue
    text = file.read_text(encoding="utf-8")
    check(not re.search(r"[\"']/(?:api/tasks|api/targets)(?:/|[?\"'])", text),
          f"raw task/target API path requires review: {relative}")
    for match in re.finditer(r"\b(apiTasks[A-Za-z0-9_]*(?:Post|Put|Patch|Delete))\s*\(", text):
        method = match.group(1)
        check(method in expected_writes or method in other_writes,
              f"unknown task write {method} in {relative}")
    for method, dto in expected_writes.items():
        for body in calls(text, method):
            seen[method] += 1
            check(relative == TASK_ADAPTER, f"unexpected {method} caller: {relative}")
            check(re.search(r"\b" + dto + r"\s*\(", body), f"{method} must use {dto}")
    for body in calls(text, "apiTasksGet"):
        check(not re.search(r"\beventType\s*:", body), f"obsolete eventType in {relative}")
    for method in ("apiTargetsTargetTypeTargetIdTagsTagIdPut", "apiTargetsTargetTypeTargetIdTagsTagIdDelete"):
        for body in calls(text, method):
            check(relative == TAG_ADAPTER and not re.search(r"\bbody\s*:", body), f"unexpected tag write in {relative}")
check(all(count == 1 for count in seen.values()), f"unexpected task write call count: {seen}")
print("Task client contract guard passed (repository-local Dart call sites and OpenAPI).")

"""Static guards and small unit checks for the health-only contract fixture."""
from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from check_contract_skeleton import (  # noqa: E402
    FIXTURE_POM,
    FIXTURE_ROOT,
    _copy_client_config,
    jar_candidates,
    select_fixture_jar,
    validate_skeleton_contract,
)

ROOT = Path(__file__).resolve().parents[3]
SERVER_POM = ROOT / "pandora_server/pom.xml"
CI_WORKFLOW = ROOT / ".github/workflows/ci.yml"
RUN_CHECKS = ROOT / "scripts/ci/run_checks.py"


def _local(tag):
    return tag.rsplit("}", 1)[-1]


def _child(element, name):
    if element is None:
        return None
    for child in element:
        if _local(child.tag) == name:
            return child
    return None


def _text(element, name):
    child = _child(element, name)
    return (child.text or "").strip() if child is not None else None


def _dependencies(pom):
    found = {}
    for element in pom.iter():
        if _local(element.tag) != "dependency":
            continue
        artifact = _text(element, "artifactId")
        if artifact:
            found[artifact] = {
                _local(child.tag): (child.text or "").strip()
                for child in element
            }
    return found


class HealthOnlyContractFixtureTest(unittest.TestCase):
    def setUp(self):
        self.server = ET.parse(SERVER_POM).getroot()
        self.fixture = ET.parse(FIXTURE_POM).getroot()

    def test_client_config_includes_generator_analysis_template(self):
        with tempfile.TemporaryDirectory() as directory:
            client = Path(directory)
            _copy_client_config(client)
            template = Path("tool/templates/generated_analysis_options.yaml")
            self.assertEqual(
                (client / template).read_bytes(),
                (ROOT / "pandora_actions" / template).read_bytes(),
            )

    def test_fixture_tracks_server_toolchain(self):
        self.assertEqual(
            _text(_child(self.fixture, "parent"), "version"),
            _text(_child(self.server, "parent"), "version"),
        )
        server_dependencies = _dependencies(self.server)
        fixture_dependencies = _dependencies(self.fixture)
        for artifact in (
            "spring-boot-starter-webmvc",
            "spring-boot-starter-actuator",
            "springdoc-openapi-starter-webmvc-ui",
        ):
            with self.subTest(artifact=artifact):
                self.assertIn(artifact, fixture_dependencies)
        self.assertEqual(
            fixture_dependencies["springdoc-openapi-starter-webmvc-ui"]["version"],
            server_dependencies["springdoc-openapi-starter-webmvc-ui"]["version"],
        )

    def test_fixture_has_no_business_controllers(self):
        sources = list((FIXTURE_ROOT / "src/main/java").rglob("*.java"))
        self.assertTrue(sources)
        for source in sources:
            text = source.read_text(encoding="utf-8")
            for annotation in (
                "@RestController",
                "@Controller",
                "@RequestMapping",
                "@GetMapping",
                "@PostMapping",
            ):
                with self.subTest(source=source.name, annotation=annotation):
                    self.assertNotIn(annotation, text)

        properties = (FIXTURE_ROOT / "src/main/resources/application.properties").read_text(
            encoding="utf-8"
        )
        self.assertIn("management.endpoints.web.exposure.include=health", properties)
        self.assertIn("springdoc.show-actuator=false", properties)

    def test_fixture_is_wired_into_ci(self):
        workflow = CI_WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("run_checks.py contract-skeleton", workflow)
        self.assertIn("contract-skeleton-diagnostics", workflow)
        self.assertIn(
            "needs: [specs, backend, frontend, contract, contract-skeleton]",
            workflow,
        )

        checks = RUN_CHECKS.read_text(encoding="utf-8")
        self.assertIn("'contract-skeleton'", checks)
        self.assertIn("args.check == 'contract-skeleton'", checks)


class SkeletonContractTest(unittest.TestCase):
    def test_accepts_empty_paths_document(self):
        document = {
            "openapi": "3.1.0",
            "info": {"title": "Pandora Actions API"},
            "paths": {},
        }
        self.assertIs(validate_skeleton_contract(document), document)

    def test_rejects_business_paths(self):
        with self.assertRaisesRegex(ValueError, "exposed OpenAPI paths"):
            validate_skeleton_contract(
                {
                    "openapi": "3.1.0",
                    "info": {"title": "Pandora Actions API"},
                    "paths": {"/api/tasks": {}},
                }
            )

    def test_rejects_invalid_openapi(self):
        with self.assertRaisesRegex(ValueError, "not OpenAPI 3"):
            validate_skeleton_contract(
                {"openapi": "2.0", "info": {"title": "Pandora Actions API"}, "paths": {}}
            )
        with self.assertRaisesRegex(ValueError, "not an object"):
            validate_skeleton_contract([])


class SelectFixtureJarTest(unittest.TestCase):
    def test_requires_exactly_one_packaged_jar(self):
        with tempfile.TemporaryDirectory() as temp:
            target = Path(temp)
            self.assertEqual(jar_candidates(target), [])
            with self.assertRaisesRegex(ValueError, "found 0: none"):
                select_fixture_jar(target)

            jar = target / "health-only-server-1.0.0.jar"
            jar.write_bytes(b"jar")
            (target / "health-only-server-1.0.0.jar.original").write_bytes(b"old")
            self.assertEqual(select_fixture_jar(target), jar)

            (target / "health-only-server-2.0.0.jar").write_bytes(b"jar")
            with self.assertRaisesRegex(ValueError, "found 2"):
                select_fixture_jar(target)

    def test_empty_jar_is_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            target = Path(temp)
            (target / "health-only-server-1.0.0.jar").write_bytes(b"")
            with self.assertRaisesRegex(ValueError, "is empty"):
                select_fixture_jar(target)


if __name__ == "__main__":
    unittest.main(verbosity=2)

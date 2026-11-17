"""Structural checks for the server foundation contract.

These are source-level checks only. Behavioural contracts are covered by the
Maven test suite; this file keeps the directory shape, controller boundary,
transaction placement and configuration secret policy from drifting.
"""
import re
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]
SERVER = ROOT / "pandora_server/src/com/pandora/server"
LAYERS = ("controller", "services", "repositories", "schema", "requests", "tests")
SECRET_KEYS = ("password", "key-store-password", "api-key")


def without_comments(source):
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
    return re.sub(r"//[^\n]*", "", source)


class BackendStructureTest(unittest.TestCase):
    def test_six_layers_are_siblings_without_default_maven_layout(self):
        for name in LAYERS:
            self.assertTrue((SERVER / name).is_dir(), name)
        self.assertFalse((ROOT / "pandora_server/src/main/java").exists())
        self.assertFalse((ROOT / "pandora_server/src/test/java").exists())

        pom = (ROOT / "pandora_server/pom.xml").read_text(encoding="utf-8")
        for fragment in (
            "<sourceDirectory>src</sourceDirectory>",
            "<testSourceDirectory>src/com/pandora/server/tests</testSourceDirectory>",
            "<exclude>com/pandora/server/tests/**</exclude>",
        ):
            with self.subTest(fragment=fragment):
                self.assertIn(fragment, pom)

    def test_environment_profiles_are_separate_and_default_to_dev(self):
        resources = ROOT / "pandora_server/src/resources"
        common = (resources / "application.yml").read_text(encoding="utf-8")
        self.assertIn("default: dev", common)
        for profile in ("dev", "test", "prod"):
            self.assertTrue((resources / f"application-{profile}.yml").is_file(), profile)

        dev = (resources / "application-dev.yml").read_text(encoding="utf-8")
        test = (resources / "application-test.yml").read_text(encoding="utf-8")
        prod = (resources / "application-prod.yml").read_text(encoding="utf-8")
        self.assertIn("${DB_NAME:pandora}", dev)
        self.assertIn("${DB_NAME:pandora_test}", test)
        self.assertIn("${DB_HOST}", prod)
        self.assertIn("${DB_PASSWORD}", prod)

    def test_controllers_do_not_import_repositories_or_service_modules(self):
        controllers = sorted((SERVER / "controller").glob("*Controller.java"))
        self.assertTrue(controllers, "controller package must not be empty")
        for path in controllers:
            source = without_comments(path.read_text(encoding="utf-8"))
            with self.subTest(controller=path.name):
                self.assertNotRegex(
                    source, r"import\s+com\.pandora\.server\.repositories\."
                )
                self.assertNotRegex(
                    source,
                    r"import\s+com\.pandora\.server\.services\.[A-Za-z0-9_]*Module\s*;",
                )

    def test_transactions_are_not_declared_in_controllers(self):
        for path in (SERVER / "controller").glob("*.java"):
            source = without_comments(path.read_text(encoding="utf-8"))
            with self.subTest(controller=path.name):
                self.assertNotIn("@Transactional", source)

        services = [path for path in (SERVER / "services").glob("*Service.java")]
        self.assertTrue(services, "service package must not be empty")
        self.assertTrue(
            any("@Transactional" in without_comments(path.read_text(encoding="utf-8"))
                for path in services),
            "no service facade declares a transaction boundary",
        )
        for path in (SERVER / "services").glob("*Module.java"):
            source = without_comments(path.read_text(encoding="utf-8"))
            with self.subTest(module=path.name):
                self.assertNotIn("@Transactional", source)

    def test_password_hashing_has_a_single_repository_entry(self):
        hits = []
        for layer in ("controller", "services", "repositories", "schema", "requests"):
            for path in (SERVER / layer).rglob("*.java"):
                source = without_comments(path.read_text(encoding="utf-8"))
                if (
                    "BCryptPasswordEncoder" in source
                    or re.search(r"\bPasswordEncoder\b", source)
                ):
                    hits.append(path.relative_to(SERVER).as_posix())
        self.assertEqual(hits, ["repositories/UserRepository.java"])

    def test_configuration_files_keep_credentials_in_environment(self):
        files = sorted((ROOT / "pandora_server/src/resources").glob("application*.yml"))
        self.assertTrue(files, "application configuration files are missing")
        for path in files:
            for line in path.read_text(encoding="utf-8").splitlines():
                stripped = line.strip()
                if stripped.startswith("#") or ":" not in stripped:
                    continue
                key, value = stripped.split(":", 1)
                if key not in SECRET_KEYS:
                    continue
                value = value.strip()
                with self.subTest(file=path.name, key=key):
                    self.assertRegex(
                        value,
                        r"^\$\{[A-Z0-9_]+(?::[^}]*)?\}$",
                        "credential-like configuration must come from the environment",
                    )


if __name__ == "__main__":
    unittest.main()

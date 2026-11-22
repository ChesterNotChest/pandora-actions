"""Static deployment-contract checks for the single-container deployment.

The spec mixes file-level architecture rules with runtime acceptance. These
tests cover only the file-level rules; runtime persistence, public reachability,
startup failure and actual health transitions stay unchecked in the test plan.
"""
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]
DOCKERFILE = ROOT / "Dockerfile"
DOCKERIGNORE = ROOT / ".dockerignore"
JENKINS = ROOT / "Jenkinsfile"
INIT = ROOT / "deploy/init-ecs.sh"
AVATAR_DOC = ROOT / "deploy/avatar-storage.md"


def read(path):
    return path.read_text(encoding="utf-8")


class DeploymentContractTest(unittest.TestCase):
    def test_runtime_image_contains_only_the_application_jar(self):
        docker = read(DOCKERFILE)
        self.assertIn("FROM eclipse-temurin:21-jre-alpine", docker)
        self.assertIn(
            "COPY --chown=pandora:pandora pandora_server/target/server-*.jar app.jar",
            docker,
        )
        self.assertNotRegex(docker.lower(), r"\b(maven|gradle|flutter|dart|jdk|javac)\b")
        self.assertNotRegex(
            docker.lower(),
            r"\b(?:apk|apt-get|yum|dnf|microdnf)\s+(?:add|install)\b",
        )
        self.assertNotIn("pandora_actions", docker)

        ignore = read(DOCKERIGNORE)
        for entry in (
            "pandora_actions",
            "pandora_server/src",
            "pandora_server/target/classes",
            "pandora_server/target/test-classes",
            "openspec",
            ".cache",
            "certs",
            ".env*",
        ):
            with self.subTest(entry=entry):
                self.assertIn(entry, ignore)

    def test_single_application_container_and_no_frontend_server(self):
        jenkins = read(JENKINS)
        init = read(INIT)
        docker = read(DOCKERFILE)
        combined = "\n".join((jenkins, init, docker)).lower()

        # Offline migration/preflight containers are ephemeral, never additional application services.
        self.assertEqual(jenkins.count("docker run -d"), 1)
        self.assertEqual(jenkins.count("docker run --rm"), 3)
        self.assertEqual(init.count("docker run"), 1)
        self.assertEqual(jenkins.count("docker run -d --init --name pandora"), 1)
        self.assertEqual(init.count('docker run -d --name "${DB_CONTAINER}"'), 1)
        self.assertEqual(jenkins.count("-p $APP_PORT:8080"), 1)
        self.assertIn("app.jar", docker)
        self.assertNotIn("nginx", combined)
        for line in combined.splitlines():
            if "docker run" in line:
                with self.subTest(line=line.strip()):
                    self.assertNotRegex(line, r"(nginx|frontend|static)")

    def test_runtime_configuration_and_secrets_are_injected(self):
        docker = read(DOCKERFILE)
        self.assertIn("ENV AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars", docker)
        for literal in (
            "DB_PASSWORD=",
            "SSL_KEYSTORE_PASSWORD=",
            "AI_API_KEY=",
            "MYSQL_ROOT_PASSWORD=",
        ):
            with self.subTest(literal=literal):
                self.assertNotIn(literal, docker)

        jenkins = read(JENKINS)
        for injected in (
            "--env-file $DEPLOY_DIR/ai.env",
            "-e DB_HOST=$DB_CONTAINER",
            "-e DB_USER=root",
            "-e DB_NAME=$DB_NAME",
            "-e DB_PASSWORD=$DB_PASSWORD",
            "-e SSL_ENABLED=true",
            "-e SSL_KEYSTORE=file:/certs/pandora.p12",
            "-e AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars",
        ):
            with self.subTest(injected=injected):
                self.assertIn(injected, jenkins)

        init = read(INIT)
        self.assertIn("openssl rand -base64 32", init)
        self.assertIn('chmod 600 "${DEPLOY_DIR}/.db-password"', init)

    def test_resource_limits_swap_and_healthcheck(self):
        jenkins = read(JENKINS)
        self.assertIn("APP_MEMORY   = '768m'", jenkins)
        self.assertIn("-m $APP_MEMORY", jenkins)

        docker = read(DOCKERFILE)
        self.assertIn("-XX:MaxRAMPercentage=70", docker)
        self.assertIn("HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3", docker)
        self.assertIn("/actuator/health", docker)
        self.assertIn("https://127.0.0.1:", docker)
        self.assertIn("http://127.0.0.1:", docker)

        init = read(INIT)
        self.assertIn("DB_MEMORY=640m", init)
        self.assertIn('-m "${DB_MEMORY}"', init)
        self.assertIn("fallocate -l 2G /swapfile", init)
        self.assertIn("swapon /swapfile", init)

    def test_database_is_not_published_and_uses_container_network(self):
        init = read(INIT)
        self.assertIn('--network "${NET}"', init)
        self.assertIn('DB_CONTAINER=pandora-mysql', init)
        self.assertIn("docker port", init)
        self.assertNotIn("-p 3306", init)

        jenkins = read(JENKINS)
        self.assertIn("--network $DOCKER_NET", jenkins)
        self.assertIn("-e DB_HOST=$DB_CONTAINER", jenkins)
        self.assertIn("DB_CONTAINER = 'pandora-mysql'", jenkins)
        self.assertNotIn("-p 3306", jenkins)

    def test_persistent_volumes_and_avatar_mounts(self):
        init = read(INIT)
        self.assertIn("-v pandora-mysql-data:/var/lib/mysql", init)
        self.assertIn("AVATAR_ROOT=/srv/pandora/avatars", init)
        self.assertIn('mkdir -p "${avatar_dir}"', init)
        self.assertIn('chown "${APP_UID}:${APP_GID}" "${avatar_dir}"', init)
        self.assertIn('chmod 700 "${avatar_dir}"', init)
        self.assertNotIn("rm -rf", init)

        jenkins = read(JENKINS)
        self.assertIn("AVATAR_STORAGE_BASE = '/srv/pandora/avatars'", jenkins)
        self.assertNotIn("AVATAR_STORAGE_BASE = '/opt/pandora", jenkins)
        self.assertIn('avatar_dir="$AVATAR_STORAGE_BASE/$avatar_env"', jenkins)
        self.assertIn("-v '$avatar_dir':/var/lib/pandora/avatars", jenkins)
        self.assertIn("-v $DEPLOY_DIR/certs:/certs:ro", jenkins)
        self.assertIn("mkdir -p '$avatar_dir'", jenkins)
        self.assertIn("chown 100:101 '$avatar_dir'", jenkins)
        self.assertIn("chmod 700 '$avatar_dir'", jenkins)
        self.assertNotIn("rm -rf '$avatar_dir'", jenkins)

        doc = read(AVATAR_DOC)
        self.assertIn("数据库和头像目录必须成对备份", doc)
        self.assertIn("chown -R 100:101", doc)
        self.assertIn("chmod -R u=rwX,g=,o=", doc)

    def test_avatar_storage_is_environment_isolated(self):
        docker = read(DOCKERFILE)
        self.assertIn("ENV AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars", docker)

        jenkins = read(JENKINS)
        self.assertIn("case \"$avatar_env\" in", jenkins)
        self.assertIn("master|main) avatar_env=master", jenkins)
        self.assertIn("*) avatar_env=dev", jenkins)

        init = read(INIT)
        self.assertIn("for avatar_env in dev master; do", init)

        doc = read(AVATAR_DOC)
        self.assertIn("/srv/pandora/avatars/dev", doc)
        self.assertIn("/srv/pandora/avatars/master", doc)


if __name__ == "__main__":
    unittest.main()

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
ENV_EXAMPLE = ROOT / ".env.example"
GITIGNORE = ROOT / ".gitignore"
APP_CONFIG = ROOT / "pandora_server/src/resources/application.yml"
PROD_CONFIG = ROOT / "pandora_server/src/resources/application-prod.yml"
OSS_CONFIG = (
    ROOT / "pandora_server/src/com/pandora/server/services/shared/oss/OssStorageConfiguration.java"
)


def read(path):
    return path.read_text(encoding="utf-8")


class DeploymentContractTest(unittest.TestCase):
    def test_runtime_image_contains_only_the_application_jar(self):
        docker = read(DOCKERFILE)
        self.assertIn("ARG JAVA_RUNTIME_IMAGE=eclipse-temurin:21-jre-noble@sha256:", docker)
        self.assertIn("FROM ${JAVA_RUNTIME_IMAGE}", docker)
        self.assertIn(
            "COPY --chown=pandora:pandora pandora_server/target/server-*.jar app.jar",
            docker,
        )
        self.assertIn("DEBIAN_FRONTEND=noninteractive apt-get install", docker)
        self.assertIn("fontconfig", docker)
        self.assertIn("fonts-dejavu-core", docker)
        self.assertIn("wget", docker)
        self.assertNotIn("libglib2.0-0t64", docker)
        self.assertNotIn("LD_LIBRARY_PATH", docker)
        self.assertNotIn("/opt/wechat", docker)
        self.assertNotIn("wechat-ocr-runtime", docker)
        self.assertNotRegex(docker.lower(), r"\b(maven|gradle|flutter|dart|jdk|javac)\b")
        self.assertNotRegex(
            docker.lower(),
            r"\b(?:apk|yum|dnf|microdnf)\s+(?:add|install)\b",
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
        self.assertNotIn("!pandora_server/target/wechat-ocr-runtime.tar.gz", ignore)

    def test_wechat_ocr_runtime_and_jna_are_absent_from_image_and_ci(self):
        docker = read(DOCKERFILE)
        ignore = read(DOCKERIGNORE)
        jenkins = read(JENKINS)
        deploy = read(ROOT / "deploy/deploy-dev.sh")
        pom = read(ROOT / "pandora_server/pom.xml")

        for token in (
            "wechat-ocr",
            "wechatocr",
            "wxocr",
            "/opt/wechat",
            "LD_LIBRARY_PATH",
            "ocr_model",
            "libWeChatOCR",
            "libwxocr",
            "prepare-wechat-ocr-runtime",
        ):
            with self.subTest(path="Dockerfile", token=token):
                self.assertNotIn(token, docker)
            with self.subTest(path="Jenkinsfile", token=token):
                self.assertNotIn(token, jenkins)
            with self.subTest(path="deploy/deploy-dev.sh", token=token):
                self.assertNotIn(token, deploy)

        self.assertNotIn("!pandora_server/target", ignore)
        self.assertNotIn("net.java.dev.jna", pom)
        self.assertNotIn("<artifactId>jna</artifactId>", pom)
        self.assertFalse((ROOT / "deploy/prepare-wechat-ocr-runtime.sh").exists())

    def test_single_application_container_and_no_frontend_server(self):
        jenkins = read(JENKINS)
        init = read(INIT)
        docker = read(DOCKERFILE)
        combined = "\n".join((jenkins, init, docker)).lower()

        # Offline preflight/migration/test containers are ephemeral, never additional services.
        self.assertEqual(jenkins.count("docker run -d"), 1)
        self.assertEqual(jenkins.count("docker run --rm"), 4)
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
        self.assertNotIn("AVATAR_STORAGE_ROOT", docker)
        for literal in (
            "DB_PASSWORD=",
            "SSL_KEYSTORE_PASSWORD=",
            "AI_API_KEY=",
            "MYSQL_ROOT_PASSWORD=",
            "OSS_ACCESS_KEY_SECRET=",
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
            "-e SPRING_PROFILES_ACTIVE=prod",
            "-e HTTP_PROXY= -e HTTPS_PROXY= -e ALL_PROXY=",
            "-e NO_PROXY=$OSS_NO_PROXY -e no_proxy=$OSS_NO_PROXY",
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

    def test_persistent_volumes_and_no_avatar_mounts(self):
        init = read(INIT)
        self.assertIn("-v pandora-mysql-data:/var/lib/mysql", init)
        self.assertNotIn("AVATAR_ROOT", init)
        self.assertNotIn("avatars-backup-", init)
        self.assertNotIn("rm -rf", init)

        jenkins = read(JENKINS)
        self.assertIn("-v $DEPLOY_DIR/certs:/certs:ro", jenkins)
        self.assertNotIn("AVATAR_STORAGE_BASE", jenkins)
        self.assertNotIn("avatars-backup-", jenkins)
        self.assertNotIn(":/var/lib/pandora/avatars", jenkins)


    def test_oss_configuration_is_external_and_environment_isolated(self):
        common = read(APP_CONFIG)
        for key in (
            "bucket: ${OSS_BUCKET:}",
            "region: ${OSS_REGION:}",
            "key-prefix: ${OSS_KEY_PREFIX:}",
            "endpoint: ${OSS_ENDPOINT:}",
            "credentials-mode: ${OSS_CREDENTIALS_MODE:}",
        ):
            with self.subTest(key=key):
                self.assertIn(key, common)

        jenkins = read(JENKINS)
        self.assertIn("--user 100:101", jenkins)
        self.assertIn("OSS_NO_PROXY", jenkins)
        self.assertNotIn("pandora-rocket", jenkins)
        self.assertNotIn("oss-cn-shanghai", jenkins)

        config = read(OSS_CONFIG)
        self.assertIn('@Profile("!test")', config)
        self.assertIn('@ConfigurationProperties(prefix = "pandora.oss")', config)
        self.assertIn("OssStorageProperties ossStorageProperties()", config)
        self.assertIn("new OssStorage(properties)", config)


    def test_local_avatar_storage_is_retired(self):
        self.assertFalse(
            (ROOT / "pandora_server/src/com/pandora/server/services/UserModule/AvatarStorage.java").exists()
        )
        self.assertFalse(
            (ROOT / "pandora_server/src/com/pandora/server/tests/UserTest/AvatarStorageTest.java").exists()
        )
        self.assertFalse((ROOT / "deploy/avatar-storage.md").exists())

        retired = (
            "AVATAR_STORAGE_ROOT",
            "AVATAR_STORAGE_BASE",
            "AVATAR_ROOT",
            "avatars-backup-",
            "/var/lib/pandora/avatars",
            "/srv/pandora/avatars",
            "pandora.avatar.storage-root",
            "deploy/avatar-storage.md",
        )
        for path in (
            DOCKERFILE,
            JENKINS,
            INIT,
            ENV_EXAMPLE,
            APP_CONFIG,
            PROD_CONFIG,
        ):
            text = read(path)
            for token in retired:
                with self.subTest(path=path.name, token=token):
                    self.assertNotIn(token, text)

        gitignore = read(GITIGNORE)
        self.assertNotIn("/storage/", gitignore)
        self.assertNotIn("/pandora_server/storage/", gitignore)

        health = read(
            ROOT / "pandora_server/src/com/pandora/server/tests/shared/HealthEndpointDatabaseDownTest.java"
        )
        self.assertNotIn("pandora.avatar.storage-root", health)



if __name__ == "__main__":
    unittest.main()

"""Keep the application's PID 1 responsible for reaping probe children."""

import re
import unittest
from pathlib import Path


class DeploymentInitTest(unittest.TestCase):
    def test_application_container_reaps_healthcheck_children(self):
        source = (Path(__file__).resolve().parents[3] / 'Jenkinsfile').read_text(
            encoding='utf-8'
        )
        commands = re.findall(r'docker run\b[^\n]*(?:\n[^\n]*\\[^\n]*)*', source)
        application_commands = [command for command in commands
                                if re.search(r'--name\s+pandora\b', command)]
        self.assertEqual(len(application_commands), 1)
        self.assertRegex(application_commands[0], r'\s--init(?:\s|$)')


if __name__ == '__main__':
    unittest.main()

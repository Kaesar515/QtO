"""Use a temporary Git index to prove force-added private paths are rejected."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

CHECKER = Path(__file__).with_name('check-repository.py').resolve()
spec = importlib.util.spec_from_file_location('publication_policy', CHECKER)
policy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy)


class PublicationIndexTest(unittest.TestCase):
    def test_private_path_classes(self):
        for path in ('id_rsa', 'config/id_ed25519', '.agents/private.md',
                     'adb_ai_live_capture.txt', 'qa_full_pass_capture.txt',
                     'config/.env.production', 'android/upload.jks',
                     'artifacts/logcat.txt', 'test-results/device.png'):
            with self.subTest(path=path):
                self.assertTrue(policy.prohibited(path))

    def test_safe_source_paths(self):
        for path in ('lib/main.dart', '.env.example', 'config/.env.example',
                     'android/app/build.gradle', 'artifacts/ReviewedSummary.md'):
            with self.subTest(path=path):
                self.assertFalse(policy.prohibited(path))

    def test_force_added_capture_fails_but_normal_source_passes(self):
        with tempfile.TemporaryDirectory(prefix='qto-publication-policy-') as temp:
            root = Path(temp)
            def git(*args):
                subprocess.run(['git', *args], cwd=root, check=True,
                               capture_output=True)
            git('init', '--quiet')
            (root / '.gitignore').write_text('artifacts/\n')
            (root / 'Example.dart').write_text('void main() {}\n')
            git('add', 'Example.dart', '.gitignore')
            def check():
                return subprocess.run(['python3', str(CHECKER)], cwd=root,
                                      capture_output=True).returncode
            self.assertEqual(check(), 0)
            (root / 'artifacts').mkdir()
            (root / 'artifacts' / 'logcat.txt').write_text('synthetic capture\n')
            git('add', '--force', 'artifacts/logcat.txt')
            self.assertEqual(check(), 1)


if __name__ == '__main__':
    unittest.main()

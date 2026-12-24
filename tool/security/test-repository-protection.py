"""Exercise Git's real ignore behavior for files that must never be staged."""
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]


class RepositoryProtectionTest(unittest.TestCase):
    def ignored(self, path):
        result = subprocess.run(
            ["git", "check-ignore", "--no-index", "--quiet", path],
            cwd=ROOT, check=False, capture_output=True,
        )
        self.assertIn(result.returncode, (0, 1), result.stderr.decode())
        return result.returncode == 0

    def test_credentials_are_ignored_in_root_and_nested_locations(self):
        for path in (
            ".env", ".env.production", "config/.env.local", "upload.jks",
            "config/upload.keystore", "secrets/client.p12", "secrets/client.pfx",
            "keys/upload.pem", ".npmrc", ".netrc", "service-account.json",
            "config/service_account_android.json", "credentials.json",
            "android/key.properties", "config/key.properties",
        ):
            with self.subTest(path=path):
                self.assertTrue(self.ignored(path), path)

    def test_raw_diagnostics_and_local_build_indexes_are_ignored(self):
        for path in (
            "artifacts/device_live.png", "artifacts/perf/run/logcat.txt",
            "test-results/run/RawDiagnostic.json", "graphify-out/graph.json",
            ".understand-anything/graph.json", ".superpowers/sdd/private.txt",
            "native/ai_core/_lmrt-arm64v8a/CMakeCache.txt",
            "native/ai_core/_litertlm-host-tools/protoc.exe",
            "adb_ai_live_2026-05-24.txt", "qa_full_pass_2026-05-26.txt",
        ):
            with self.subTest(path=path):
                self.assertTrue(self.ignored(path), path)

    def test_safe_source_templates_and_aggregate_guides_remain_trackable(self):
        for path in (
            ".env.example", "config/.env.example", "pubspec.lock",
            "android/app/build.gradle", "lib/main.dart", "README.md",
            "docs/development/BuildGuide.md", "tool/security/check-repository.py",
            "test-results/VerificationSummary.md", "artifacts/README.md",
        ):
            with self.subTest(path=path):
                self.assertFalse(self.ignored(path), path)


if __name__ == "__main__":
    unittest.main()

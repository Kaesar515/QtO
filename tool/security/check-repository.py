"""Reject credential files and raw local captures in the Git publication index."""
from pathlib import PurePosixPath
import subprocess
import sys


def prohibited(path):
    name = PurePosixPath(path).name.lower()
    if name == '.env.example':
        return False
    if name == '.env' or name.startswith('.env.'):
        return True
    if PurePosixPath(name).suffix in {'.jks', '.keystore', '.p12', '.pfx', '.pem', '.key'}:
        return True
    if name in {'.npmrc', '.netrc', 'key.properties', 'id_rsa', 'id_dsa', 'id_ecdsa', 'id_ed25519'}:
        return True
    if name.endswith('.json') and name.startswith(
        ('credentials', 'service-account', 'service_account', 'client_secret')
    ):
        return True
    if path.startswith(('artifacts/', 'test-results/')) and not name.endswith('.md'):
        return True
    if '/' not in path and path.startswith(('adb_ai_live_', 'qa_full_pass_')):
        return True
    return path.startswith((
        'graphify-out/', '.understand-anything/', '.superpowers/', '.codex/',
        '.claude/', '.agents/', 'native/ai_core/_lmrt-arm64v8a/',
        'native/ai_core/_litertlm-host-tools/',
    ))


def main():
    result = subprocess.run(
        ['git', 'ls-files', '-z'], capture_output=True, check=True,
    )
    paths = [p.decode('utf-8') for p in result.stdout.split(b'\0') if p]
    rejected = [path for path in paths if prohibited(path)]
    if rejected:
        print('Publication index contains credential files or raw local artifacts:')
        for path in rejected:
            print('  ' + path)
        print('Preserve private copies before removing files from the index; history needs separate review.')
        return 1
    print('Tracked-path publication policy passed; this is not a history/content/rights clearance.')
    return 0


if __name__ == '__main__':
    sys.exit(main())

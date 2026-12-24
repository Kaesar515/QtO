"""Verify the pinned scanner blocks a generated fake credential and redacts it."""
import json
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile


def main():
    scanner = str(Path(sys.argv[1]).resolve())
    with tempfile.TemporaryDirectory(prefix='qto-scanner-check-') as folder:
        root = Path(folder)
        report = root / 'report.json'
        source = root / 'source'
        source.mkdir()
        fixture = source / 'config.txt'
        fixture.write_text('model_id=example-model\n')
        command = [scanner, 'dir', str(source), '--redact=100', '--no-banner',
                   '--no-color', '--exit-code=10', '--report-format=json',
                   '--report-path=' + str(report)]
        safe = subprocess.run(command, capture_output=True, check=False)
        if safe.returncode != 0:
            raise RuntimeError('Scanner rejected harmless synthetic configuration')
        token = 'ghp_' + secrets.token_hex(20)
        fixture.write_text('api_key=' + token + '\n')
        blocked = subprocess.run(command, capture_output=True, check=False)
        if blocked.returncode != 10 or not report.is_file():
            raise RuntimeError('Scanner did not block the generated fake credential')
        output = report.read_text()
        if not json.loads(output):
            raise RuntimeError('Scanner returned an empty finding report')
        if token in output or token.encode() in blocked.stdout + blocked.stderr:
            raise RuntimeError('Scanner output exposed the generated credential')
    print('Scanner negative/positive/redaction checks passed using local synthetic data.')


if __name__ == '__main__':
    main()

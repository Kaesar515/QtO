import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L10N_DIR = ROOT / 'lib' / 'l10n'
ENGLISH_PATH = L10N_DIR / 'app_en.arb'
LOCALE_FILES = (
    L10N_DIR / 'app_ar.arb',
    L10N_DIR / 'app_de.arb',
    L10N_DIR / 'app_ru.arb',
)
SUSPICIOUS_FRAGMENTS = (
    '??',
    'Ã',
    '�',
    'f?r',
    'wÃ',
    'Gerat',
    'Men?',
    'Restore from file',
)


def load_arb(path: Path) -> dict:
    return json.loads(path.read_text(encoding='utf-8'))


def message_keys(arb: dict) -> set[str]:
    return {key for key in arb.keys() if not key.startswith('@')}


def main() -> int:
    english = load_arb(ENGLISH_PATH)
    english_keys = message_keys(english)
    failures: list[str] = []

    for locale_path in LOCALE_FILES:
        localized = load_arb(locale_path)
        localized_keys = message_keys(localized)
        missing = sorted(english_keys - localized_keys)
        extra = sorted(localized_keys - english_keys)
        if missing:
            failures.append(f'{locale_path.name}: missing keys {missing}')
        if extra:
            failures.append(f'{locale_path.name}: unexpected keys {extra}')

        corrupted = sorted(
            key
            for key, value in localized.items()
            if not key.startswith('@')
            and isinstance(value, str)
            and any(fragment in value for fragment in SUSPICIOUS_FRAGMENTS)
        )
        if corrupted:
            failures.append(f'{locale_path.name}: suspicious values {corrupted}')

    if failures:
        for failure in failures:
            print(failure, file=sys.stderr)
        return 1

    print('Locale resources look clean.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

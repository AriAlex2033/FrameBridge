#!/usr/bin/env python3
"""Validate a source checkout without network, Git credentials or a device."""
from pathlib import Path
import plistlib
import re
import sys

root = Path(__file__).resolve().parents[1]
info = plistlib.loads((root / 'Info.plist').read_bytes())
version = info['CFBundleShortVersionString']
errors = []
for name in ['LICENSE', 'NOTICE.md', 'SECURITY.md', 'PRIVACY.md', 'CONTRIBUTING.md',
             '.github/ISSUE_TEMPLATE/bug_report.yml', '.github/ISSUE_TEMPLATE/feature_request.yml',
             '.github/pull_request_template.md', '.github/workflows/check.yml']:
    if not (root / name).is_file() or not (root / name).stat().st_size:
        errors.append(f'Missing {name}')
for name in ['README.md', 'Docs/安装与使用.txt', 'CHANGELOG.md']:
    if version not in (root / name).read_text(encoding='utf-8')[:500]:
        errors.append(f'{name} does not describe {version}')
for doc in [*root.glob('*.md'), *(root / 'Docs').rglob('*.md')]:
    for target in re.findall(r'(?:\]\(|src=")([^)"\s]+)', doc.read_text(encoding='utf-8')):
        if target.startswith(('https://', 'http://', '#', 'mailto:')):
            continue
        path = (doc.parent / target.split('#')[0]).resolve()
        if root not in path.parents or not path.exists():
            errors.append(f'{doc.name} missing {target}')
headers = list((root / 'Sources/Hardware/DeckLink').glob('*.h'))
if len(headers) < 8 or any(b'-LICENSE-END-' not in f.read_bytes() for f in headers):
    errors.append('Check DeckLink source notices')
if errors:
    sys.exit('\n'.join(errors))
print(f'PASS FrameBridge {version} metadata, release docs, local links, notices and feedback templates')

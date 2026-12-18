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
for name in ['README.md', 'README.zh-CN.md', 'Docs/安装与使用.txt', 'CHANGELOG.md']:
    if version not in (root / name).read_text(encoding='utf-8')[:1024]:
        errors.append(f'{name} does not describe {version}')
for a, b in [('README.md', 'README.zh-CN.md'), ('Docs/User-Guide.md', 'Docs/使用指南.md')]:
    for src, dest, active in [(a, b, 'en'), (b, a, 'zh')]:
        header = (root / src).read_text(encoding='utf-8').partition('</p>')[0]
        if f'href="{Path(dest).name}"' not in header or f'Images/{active}-active.svg' not in header:
            errors.append(f'{src} needs a language switch to {dest}')
for doc in [*root.glob('*.md'), *(root / 'Docs').rglob('*.md')]:
    for target in re.findall(r'(?:\]\(|(?:src|href)=")([^)"\s]+)', doc.read_text(encoding='utf-8')):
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

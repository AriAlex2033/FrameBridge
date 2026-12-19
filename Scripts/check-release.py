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
for name in ['LICENSE', 'NOTICE.md', '.github/SECURITY.md', 'Docs/PRIVACY.md',
             '.github/CONTRIBUTING.md', 'Docs/site/style.css', 'Docs/site/language.js',
             '.github/ISSUE_TEMPLATE/bug_report.yml', '.github/ISSUE_TEMPLATE/feature_request.yml',
             '.github/pull_request_template.md', '.github/workflows/check.yml']:
    if not (root / name).is_file() or not (root / name).stat().st_size:
        errors.append(f'Missing {name}')
for name in ['README.md', 'README.zh-CN.md', 'Docs/安装与使用.txt', 'Docs/CHANGELOG.md']:
    if version not in (root / name).read_text(encoding='utf-8')[:1024]:
        errors.append(f'{name} does not describe {version}')
for src, dest, active in [('User-Guide.md', '使用指南.md', 'en'), ('使用指南.md', 'User-Guide.md', 'zh')]:
    header = (root / 'Docs' / src).read_text(encoding='utf-8').partition('</p>')[0]
    if f'href="{dest}"' not in header or f'Images/{active}-active.svg' not in header:
        errors.append(f'{src} needs a language switch to {dest}')

# Public download and language-specific quick starts must match the release.
site = root / 'Docs/site'
page = (site / 'index.html').read_text(encoding='utf-8')
readme = (root / 'README.md').read_text(encoding='utf-8')
mac = f'FrameBridge-{version}-macOS-arm64.zip'
url = f'https://github.com/AriAlex2033/FrameBridge/releases/download/v{version}/{mac}'
if '<html lang="en">' not in page or '<details>' not in readme:
    errors.append('Check the English landing page and inline README language selector')
for lang, locale in [('en', 'en'), ('zh', 'zh-CN')]:
    guide = f'FrameBridge-{version}-{lang}'
    pdf = f'https://arialex2033.github.io/FrameBridge/{guide}.pdf'
    for suffix, signature in [('pdf', b'%PDF-'), ('png', b'\x89PNG')]:
        asset = site / f'{guide}.{suffix}'
        if not asset.is_file() or not asset.read_bytes().startswith(signature):
            errors.append(f'Missing or invalid {asset.name}')
    if (f'data-lang="{locale}"' not in page or f'{guide}.png' not in page
            or not 0 <= page.find(url) < page.find(f'{guide}.pdf')):
        errors.append(f'Check the {lang} download button and quick start')
    files = ['README.md'] if lang == 'en' else ['README.md', 'README.zh-CN.md']
    for name in files:
        content = (root / name).read_text(encoding='utf-8')
        if (f'href="{url}"><img src="Docs/Images/download-{lang}.svg"' not in content
                or not 0 <= content.find(f'download-{lang}.svg') < content.find(pdf)
                or f'Docs/site/{guide}.png' not in content):
            errors.append(f'Check the {lang} download and PDF links in {name}')
# The source ZIP contains this exact checkout. Its own digest belongs beside
# the archive on the release, so including it here would be self-referential.
sums = (site / 'SHA256SUMS.txt').read_text(encoding='utf-8')
source_sum = url.removesuffix(mac) + f'FrameBridge-{version}-source.zip.sha256'
if not re.search(r'^[0-9a-f]{64}  ' + re.escape(mac) + '$', sums, re.M):
    errors.append(f'Missing checksum for {mac}')
if f'href="{source_sum}"' not in page or source_sum not in sums:
    errors.append('Link the source checksum from both the website and SHA256SUMS.txt')

for doc in [*root.glob('*.md'), *(root / 'Docs').rglob('*.md'), *(root / '.github').glob('*.md')]:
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

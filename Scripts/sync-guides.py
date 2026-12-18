#!/usr/bin/env python3
"""Copy the user-facing sections of each guide below its PDF in the READMEs."""
import argparse
import posixpath
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
GUIDES = {'en': 'User-Guide.md', 'zh': '使用指南.md'}


def inline_guide(lang):
    source = (ROOT / 'Docs' / GUIDES[lang]).read_text(encoding='utf-8')
    start = source.index('<!-- guide:start -->') + len('<!-- guide:start -->')
    body = source[start:source.index('<!-- guide:end -->', start)].strip()
    if not body or not body.startswith('## '):
        raise ValueError(f'Check guide section in {GUIDES[lang]}')

    def resolve(match):
        target = match.group(2)
        if target.startswith(('#', '/')) or re.match(r'^[a-zA-Z][\w+.-]*:', target):
            return match.group(0)
        return match.group(1) + posixpath.normpath('Docs/' + target)

    # Rebase inline Markdown links and HTML images from Docs/ to the repository root.
    body = re.sub(r'(\]\(|(?:href|src)=")([^)"\s]+)', resolve, body)
    return re.sub(r'^(#{2,5}) ', r'#\1 ', body, flags=re.M)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Report stale content without writing')
    args = parser.parse_args()
    stale = []
    for name, languages in [('README.md', ('en', 'zh')), ('README.zh-CN.md', ('zh',))]:
        path = ROOT / name
        original = updated = path.read_text(encoding='utf-8')
        for lang in languages:
            marker, end = f'<!-- guide:{lang} -->', f'<!-- /guide:{lang} -->'
            if updated.count(marker) != 1 or updated.count(end) != 1:
                raise ValueError(f'Check the {lang} guide markers in {name}')
            start = updated.index(marker) + len(marker)
            stop = updated.index(end, start)
            if f'-{lang}.png"' not in updated[:start]:
                raise ValueError(f'Missing {lang} PDF preview before the guide in {name}')
            updated = updated[:start] + '\n\n' + inline_guide(lang) + '\n\n' + updated[stop:]
        if original != updated:
            if args.check:
                stale.append(name)
            else:
                path.write_text(updated, encoding='utf-8')
                print(f'Updated {name}')
    if stale:
        raise SystemExit(f'Outdated {", ".join(stale)}. Run python3 Scripts/sync-guides.py')
    if args.check:
        print('PASS Both READMEs contain the full guides after their PDF previews')


if __name__ == '__main__':
    main()

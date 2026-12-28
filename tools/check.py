#!/usr/bin/env python3
"""Строит INDEX.md и показывает ссылки на отсутствующие файлы (вне archive/docs)."""
import os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = re.compile(r'[\w.-]+\.(?:py|sh|cpp|mm)\b')

files = []
for d, dirs, names in os.walk(ROOT):
    dirs[:] = [x for x in dirs if x not in ('.git', '__pycache__')]
    files += [os.path.relpath(os.path.join(d, n), ROOT) for n in names
              if n not in ('INDEX.md', '.DS_Store')]
files.sort()
have = {os.path.basename(f) for f in files}

with open(os.path.join(ROOT, 'INDEX.md'), 'w', encoding='utf-8') as out:
    out.write('# Все файлы репозитория (генерируется tools/check.py, руками не править)\n\n')
    out.writelines(f'- {f}\n' for f in files)

missing = {}
for f in files:
    if f.endswith('.md') and not f.startswith('archive' + os.sep):
        with open(os.path.join(ROOT, f), encoding='utf-8', errors='replace') as h:
            for name in REF.findall(h.read()):
                if name not in have:
                    missing.setdefault(name, f)
print(f'Файлов: {len(files)}. Отсутствующих ссылок: {len(missing)}')
for name, where in sorted(missing.items()):
    print(f'  НЕТ ФАЙЛА: {name}  (упомянут в {where})')
raise SystemExit(1 if missing else 0)

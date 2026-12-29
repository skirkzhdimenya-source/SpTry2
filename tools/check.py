#!/usr/bin/env python3
"""Строит INDEX.md и показывает ссылки на отсутствующие файлы (вне archive/docs)."""
import os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXCLUDED_DIRS = {
    os.path.join(ROOT, 'big'),
    os.path.join(ROOT, 'tools', 'bin'),
    os.path.join(ROOT, 'tools', 'obj'),
}
REF = re.compile(r'[\w.-]+\.(?:py|sh|cpp|mm)\b')

files = []
for d, dirs, names in os.walk(ROOT):
    dirs[:] = [x for x in dirs if x not in ('.git', '__pycache__')
               and os.path.abspath(os.path.join(d, x)) not in EXCLUDED_DIRS]
    files += [os.path.relpath(os.path.join(d, n), ROOT) for n in names
              if n not in ('INDEX.md', '.DS_Store')]
files.sort()
have = {os.path.basename(f) for f in files}

with open(os.path.join(ROOT, 'INDEX.md'), 'w', encoding='utf-8') as out:
    out.write('# Все файлы репозитория (генерируется tools/check.py, руками не править)\n\n')
    out.writelines(f'- {f}\n' for f in files)

LIMIT = 50 * 1000 * 1000
problems = [f'БОЛЬШЕ 50 МБ, перенести в big/<раздел>/: {f}' for f in files
            if os.path.getsize(os.path.join(ROOT, f)) > LIMIT]

# Каталог больших файлов. Описания пишутся после " : " и сохраняются.
BIG = os.path.join(ROOT, 'big')
CAT = os.path.join(ROOT, 'BIG_FILES.md')
if os.path.isdir(BIG):
    desc = {}
    if os.path.exists(CAT):
        with open(CAT, encoding='utf-8') as h:
            for line in h:
                m = re.match(r'- `(.+?)`.*? : (.*)', line)
                if m:
                    desc[m[1]] = m[2].strip()
    items = []
    for d, dirs, names in os.walk(BIG):
        rel = os.path.relpath(d, ROOT)
        if d != BIG:
            items.append((rel + '/', ''))
        for n in names:
            if n != '.DS_Store':
                size = os.path.getsize(os.path.join(d, n)) / 1e6
                items.append((os.path.join(rel, n), f' ({size:.0f} МБ)'))
    with open(CAT, 'w', encoding='utf-8') as out:
        out.write('# Большие файлы (только на Mac, не в git)\n\n')
        for path, size in sorted(items):
            text = desc.get(path, 'НЕТ ОПИСАНИЯ')
            out.write(f'- `{path}`{size} : {text}\n')
            if text == 'НЕТ ОПИСАНИЯ':
                problems.append(f'нет описания в BIG_FILES.md: {path}')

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
cat = os.path.join(ROOT, 'FOLDERS.md')
known = open(cat, encoding='utf-8').read() if os.path.exists(cat) else ''
for d in sorted({os.path.dirname(f) for f in files}):
    if d and d.split(os.sep)[0] != 'archive':
        if f'`{d}/`' not in known:
            problems.append(f'папки нет в FOLDERS.md: {d}/')
        if re.search(r'20\d{6}', d):
            problems.append(f'дата в имени папки: {d}/')
for p in problems:
    print('  ' + p)
raise SystemExit(1 if missing or problems else 0)

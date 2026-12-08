# Validate then package Forgewise. Refuses to zip a broken addon.
import os, sys, zipfile
from luaparser import ast
HERE = os.path.dirname(os.path.abspath(__file__))
root = os.path.join(HERE, '..', 'Forgewise')
dist = os.path.join(HERE, '..', 'dist')
os.makedirs(dist, exist_ok=True)
toc = open(f'{root}/Forgewise.toc').read()
errors = []
if '## Interface:' not in toc: errors.append('TOC missing ## Interface')
listed = [l.strip() for l in toc.splitlines() if l.strip().endswith('.lua')]
if not listed: errors.append('TOC lists no files')
for f in listed:
    p = f'{root}/{f}'
    if not os.path.exists(p) or os.path.getsize(p) == 0: errors.append(f'{f} missing or empty'); continue
    src_ = open(p).read()
    # WoW runs Lua 5.1: no goto or ::labels:: (newer parsers accept them)
    import re as _re
    for n_, line_ in enumerate(src_.splitlines(), 1):
        code_ = _re.sub(r'"(\\.|[^"\\])*"|\'(\\.|[^\'\\])*\'', '""', line_).split('--')[0]
        if _re.search(r'\bgoto\s+[A-Za-z_]', code_) or _re.search(r'::[A-Za-z_]\w*::', code_):
            errors.append(f'{f}:{n_}: goto/labels are not Lua 5.1')
    try: ast.parse(src_)
    except Exception as e: errors.append(f'{f}: {e}')
import xml.dom.minidom
xmls = [l.strip() for l in toc.splitlines() if l.strip().endswith('.xml')]
for f in xmls + (['Bindings.xml'] if os.path.exists(f'{root}/Bindings.xml') else []):
    p = f'{root}/{f}'
    if not os.path.exists(p): errors.append(f'{f} missing'); continue
    try: xml.dom.minidom.parse(p)
    except Exception as e: errors.append(f'{f}: {e}')
for f in os.listdir(root):
    if (f.endswith('.lua') and f not in listed) or (f.endswith('.xml') and f not in xmls and f != 'Bindings.xml'): errors.append(f'{f} not listed in TOC')
if errors:
    print('BUILD FAILED:'); [print(' -', e) for e in errors]; sys.exit(1)
import re as _re
ver = _re.search(r'## Version:\s*(\S+)', toc).group(1)
out = os.path.join(dist, f'Forgewise-{ver}.zip')
import glob
for old in glob.glob(os.path.join(dist, 'Forgewise*.zip')): os.remove(old)
if os.path.exists(out): os.remove(out)
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for d, _, files in sorted(os.walk(root)):
        for f in sorted(files):
            full = os.path.join(d, f)
            z.write(full, 'Forgewise/' + os.path.relpath(full, root))
print(f'OK: {len(listed)} Lua files validated, packaged {out}')

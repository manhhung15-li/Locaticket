import os
import re

# Determine lib folder inside the 'locaticket' project directory
possible_lib = os.path.join(os.getcwd(), 'lib')
if not os.path.isdir(possible_lib):
    possible_lib = os.path.join(os.getcwd(), 'locaticket', 'lib')
    if not os.path.isdir(possible_lib):
        raise SystemExit('Could not find lib/ directory in workspace or locaticket/lib')
root = possible_lib
files = []
for dirpath, _, filenames in os.walk(root):
    for f in filenames:
        if f.endswith('.dart'):
            files.append(os.path.relpath(os.path.join(dirpath, f), start=os.getcwd()))

usage = {}
all_text = {}
for f in files:
    path = os.path.join(os.getcwd(), f)
    try:
        with open(path, 'r', encoding='utf-8') as fh:
            all_text[f] = fh.read()
    except Exception as e:
        all_text[f] = ''

for f in files:
    basename = os.path.splitext(os.path.basename(f))[0]
    count = 0
    for other, text in all_text.items():
        if re.search(r"\b" + re.escape(basename) + r"\b", text):
            count += 1
    usage[f] = count

print('Checked', len(files), 'Dart files in lib/')
print('\nFiles that appear only in themselves (count==1) - likely unused:')
for f, c in sorted(usage.items(), key=lambda x: x[1]):
    if c == 1:
        print(f)

print('\nFiles with low reference counts (<=2):')
for f, c in sorted(usage.items(), key=lambda x: x[1]):
    if c <= 2:
        print(f, c)

# also print full list for manual review
print('\nAll files and counts:')
for f, c in sorted(usage.items()):
    print(c, f)

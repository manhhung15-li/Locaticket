import re
import os

root = os.path.join(os.getcwd(), 'locaticket', 'lib') if os.path.isdir(os.path.join(os.getcwd(), 'locaticket','lib')) else os.path.join(os.getcwd(), 'lib')
print('Root:', root)
pattern = re.compile(r"\.withOpacity\(([^)]+)\)")
count=0
for dirpath, _, filenames in os.walk(root):
    for f in filenames:
        if f.endswith('.dart'):
            path = os.path.join(dirpath, f)
            with open(path, 'r', encoding='utf-8') as fh:
                s = fh.read()
            new_s, n = pattern.subn(r'.withAlpha((\1*255).round())', s)
            if n>0:
                with open(path, 'w', encoding='utf-8') as fh:
                    fh.write(new_s)
                print('Patched', path, 'replacements:', n)
                count+=n
print('Total replacements:', count)

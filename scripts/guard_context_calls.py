import os
import re
root = os.path.join(os.getcwd(), 'locaticket', 'lib') if os.path.isdir(os.path.join(os.getcwd(),'locaticket','lib')) else os.path.join(os.getcwd(),'lib')
print('Root:', root)
replacements = 0
for dirpath, _, filenames in os.walk(root):
    for f in filenames:
        if f.endswith('.dart'):
            path = os.path.join(dirpath, f)
            with open(path, 'r', encoding='utf-8') as fh:
                s = fh.read()
            new = s
            new = new.replace('ScaffoldMessenger.of(context).showSnackBar(', 'if (mounted) ScaffoldMessenger.of(context).showSnackBar(')
            new = new.replace('Navigator.pop(context);', 'if (mounted) Navigator.pop(context);')
            if new != s:
                with open(path, 'w', encoding='utf-8') as fh:
                    fh.write(new)
                print('Patched', path)
                replacements += 1
print('Files patched:', replacements)

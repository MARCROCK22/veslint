"""own_paths.py < lines: lines of veslint (or of tests/eslint_lines.py) whose messages do not have the
current directory. The messages of the React Compiler's rules (react-hooks/*) show the code they are about
below the absolute path of the file: here it is relative to the current directory, with / on
every system."""
import os
import re
import sys

sys.stdin.reconfigure(encoding='utf-8', errors='surrogateescape', newline='\n')
sys.stdout.reconfigure(encoding='utf-8', errors='surrogateescape', newline='\n')
root = (os.getcwd() + os.sep).replace('\\', '\\\\')
path = re.compile(r'(?<=\\n)' + re.escape(root) + r'((?:[^:\t\\]|\\\\)+)(?=:\d+:\d+\\n)', re.IGNORECASE if os.name == 'nt' else 0)
for line in sys.stdin:
    if '\treact-hooks/' in line:
        line = path.sub(lambda m: m[1].replace('\\\\', '/'), line)
    sys.stdout.write(line)

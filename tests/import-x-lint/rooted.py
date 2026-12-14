#!/usr/bin/env python3
# rooted.py DIR: the lines of stdin with the paths under DIR (the ones import-x/no-duplicates tells) as
# `<root>/…`, for expected.txt to be the same in every checkout; on Windows, with `/` in every path.
import os
import re
import sys

root = os.path.abspath(sys.argv[1])
text = sys.stdin.buffer.read().decode('utf-8', 'surrogateescape')
text = re.sub(re.escape(root) + r"([\\/][^'\t\n]*)", lambda m: '<root>' + m[1].replace('\\', '/'), text)
if os.name == 'nt':
    # The path a line starts with, and the ones its message has, where each `\\` is written twice.
    text = text.replace('\\\\', '/').replace(root.replace('\\', '/') + '/', '<root>/')
    text = re.sub(r'^[^\t\n]*', lambda m: m[0].replace('\\', '/'), text, flags=re.M)
sys.stdout.buffer.write(text.encode('utf-8', 'surrogateescape'))

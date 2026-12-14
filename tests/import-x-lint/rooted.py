#!/usr/bin/env python3
# rooted.py DIR: the lines of stdin with the paths under DIR (the ones import-x/no-duplicates tells) as
# `<root>/…`, for expected.txt to be the same in every checkout.
import os
import re
import sys

root = os.path.abspath(sys.argv[1])
text = sys.stdin.buffer.read().decode('utf-8', 'surrogateescape')
text = re.sub(re.escape(root) + r"([\\/][^'\t\n]*)", lambda m: '<root>' + m[1].replace('\\', '/'), text)
sys.stdout.buffer.write(text.encode('utf-8', 'surrogateescape'))

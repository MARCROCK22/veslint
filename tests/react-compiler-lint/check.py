#!/usr/bin/env python3
"""check.py <veslint> <work dir>: the React Compiler's own test cases (cases.json, see pin.mjs) give
exactly what ESLint gives, with each set of options."""
import json
import os
import re
import subprocess
import sys

binary, work = os.path.abspath(sys.argv[1]), os.path.realpath(sys.argv[2])
data = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cases.json'), encoding='utf-8'))
files = {}
for case in data['cases']:
    path = os.path.join(work, 'files', case['name'])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='') as out:
        out.write(case['code'])
    files[os.path.relpath(path, work).replace(os.sep, '/')] = case
with open(os.path.join(work, 'tsconfig.json'), 'w', encoding='utf-8') as out:
    json.dump({'compilerOptions': {'jsx': 'preserve', 'noEmit': True, 'types': []}, 'include': ['files/**/*']}, out)

failed = 0
total = 0
for name, options in data['sets'].items():
    config = os.path.join(work, f'{name}.json')
    with open(config, 'w', encoding='utf-8') as out:
        json.dump({'rules': {f'react-hooks/{r}': ['error', options] if options else 'error' for r in data['rules']}}, out)
    run = subprocess.run([binary, '--config', config, '--fixes', 'files'], cwd=work, capture_output=True)
    if run.returncode not in (0, 1):
        print(f'{name}: exit {run.returncode}: {run.stderr.decode("utf-8", "replace")[:2000]}')
        sys.exit(1)
    got = {}
    for line in run.stdout.decode('utf-8').split('\n'):
        match = re.match(r'^(.*?):(\d+:\d+)\t(react-hooks/[\w-]+)\t\w*\t(.*)$', line)
        if match:
            got.setdefault(match[1].replace('\\', '/'), []).append(f'{match[2]}\t{match[3]}\t{match[4]}')
    for file, case in files.items():
        theirs = case['expected'].get(name, [])
        # The messages have the file's absolute path, and its backslashes are escaped.
        path = os.path.join(work, 'files', *case['name'].split('/')).replace('\\', '\\\\')
        ours = sorted(line.replace(path, case['name']) for line in got.pop(file, []))
        total += len(theirs)
        if sorted(theirs) != ours:
            failed += 1
            if failed <= 10:
                print(f'{name} {file}')
                for line in theirs:
                    if line not in ours:
                        print(f'  - {line[:400]}')
                for line in ours:
                    if line not in theirs:
                        print(f'  + {line[:400]}')
    for file in got:
        failed += 1
        print(f'{name}: reports in an unknown file: {file}')
print(f'{len(files)} cases, {len(data["sets"])} sets of options, {total} problems, {failed} files differ')
sys.exit(1 if failed else 0)

#!/usr/bin/env python3
"""profile_stacks.py: reads the stacks of tests/bench/profile.sh.

  perf script -F comm,tid,ip,sym,dso | profile_stacks.py fold   the stacks, one a line: the command, the
                                          frames from the outermost (`function@file`), and the samples
  profile_stacks.py top FILE [N]          the functions with most samples of their own and with those of
                                          what they call, and the samples of each file (binary, kernel)
  profile_stacks.py under FILE REGEX [N]  the same of the samples with a frame that matches
  profile_stacks.py callers FILE REGEX [N]  who calls the function (the closest frame above)"""
import collections
import gzip
import os
import re
import sys


def fold(lines):
    stacks, comm, frames = collections.Counter(), None, []
    for line in lines:
        line = line.rstrip('\n')
        if not line:
            if comm is not None:
                stacks[';'.join([comm] + frames[::-1])] += 1
            comm, frames = None, []
        elif not line[0].isspace():
            comm = re.sub(r'\s+\d+\s*$', '', line).strip().replace(';', ':').replace(' ', '_')
        else:
            m = re.match(r'\s+[0-9a-f]+ (.*) \(([^()]*(?:\([^()]*\))?)\)$', line)
            if m:
                name = m[1].replace(';', ':')
                frames.append(f'{name}@{os.path.basename(m[2])}')
            elif comm is None:
                comm = line.strip().split()[0]
    for stack, count in stacks.items():
        print(stack, count)


def read(path):
    with gzip.open(path, 'rt', encoding='utf-8', errors='replace') as f:
        for line in f:
            stack, count = line.rstrip('\n').rsplit(' ', 1)
            comm, *frames = stack.split(';')
            yield comm, frames, int(count)


def show(title, counter, total, n):
    print(f'-- {title}')
    for name, count in counter.most_common(n):
        print(f'{100 * count / total:6.2f} %  {name}')


def top(rows, n, total):
    own, whole, files = collections.Counter(), collections.Counter(), collections.Counter()
    for _, frames, count in rows:
        if not frames:
            continue
        own[frames[-1]] += count
        files[frames[-1].rsplit('@', 1)[1]] += count
        for frame in set(frames):
            whole[frame] += count
    show('files', files, total, 8)
    show('own', own, total, n)
    show('with what they call', whole, total, n)


def main():
    if sys.argv[1] == 'fold':
        fold(sys.stdin)
        return
    rows = list(read(sys.argv[2]))
    total = sum(count for _, _, count in rows)
    if sys.argv[1] == 'top':
        print(f'{total} samples')
        top(rows, int(sys.argv[3]) if len(sys.argv) > 3 else 40, total)
        return
    pattern, n = re.compile(sys.argv[3]), int(sys.argv[4]) if len(sys.argv) > 4 else 40
    found = [(comm, frames, count) for comm, frames, count in rows if any(pattern.search(f) for f in frames)]
    print(f'{sum(c for *_, c in found)} of {total} samples')
    if sys.argv[1] == 'under':
        top(found, n, total)
    else:
        callers = collections.Counter()
        for _, frames, count in found:
            last = max(i for i, frame in enumerate(frames) if pattern.search(frame))
            above = next((f for f in frames[:last][::-1] if not pattern.search(f)), '(none)')
            callers[above] += count
        show('callers', callers, total, n)


if __name__ == '__main__':
    main()

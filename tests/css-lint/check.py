#!/usr/bin/env python3
"""check.py VESLINT DIRECTORY: the projects of tests/css-lint with veslint (css_files.v, rules/css_file.v),
which must give what ESLint gives (pinned by pin.sh) and, in notices.txt, what it tells it does not
lint. Prints a line `ok     …` or `FAIL   …` for each check. It needs bun, build/eval,
build/upstream/css-deps and build/upstream/plugins-new, which resolve the configurations; DIRECTORY, which is
empty, is for the files it writes."""
import difflib
import json
import os
import re
import shutil
import subprocess
import sys

sys.stdout.reconfigure(encoding='utf-8', newline='\n')
veslint, work = os.path.abspath(sys.argv[1]), os.path.realpath(sys.argv[2])
os.makedirs(work, exist_ok=True)
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(os.path.dirname(here))
env = {**os.environ, 'VESLINT_CONFIG_CACHE': '0', 'VESLINT_ESLINT_DIR': os.path.join(root, 'build/upstream/css-deps')}


def run(args, cwd, **more):
    """The lines of stdout, stderr, and the exit code."""
    done = subprocess.run([veslint, *args], cwd=cwd, env={**env, **more}, capture_output=True, timeout=300)
    return done.stdout.decode('utf-8'), done.stderr.decode('utf-8'), done.returncode


def in_order(stdout):
    """The lines with / in the paths, the files in the order of their paths."""
    lines = stdout.split('\n')[:-1]
    if os.name == 'nt':
        lines = [re.sub(r'^[^:\t]*', lambda m: m[0].replace('\\', '/'), line) for line in lines]
    return sorted(lines, key=lambda line: line.split(':', 1)[0].encode())


def notices(stderr):
    lines = [line for line in stderr.split('\n') if line.startswith('warning: ')]
    return [line.replace('\\', '/') if os.name == 'nt' else line for line in lines]


def read(*path):
    with open(os.path.join(here, *path), encoding='utf-8', newline='') as f:
        return f.read()


def check(label, *pairs):
    """Each pair is what is expected and what there is, in the same shape."""
    differences = []
    for expected, got in pairs:
        if expected != got:
            if isinstance(expected, list) and isinstance(got, list):
                differences += difflib.unified_diff(expected, got, 'expected', 'veslint', lineterm='', n=0)
            else:
                differences += [f'expected {expected!r}', f'veslint  {got!r}']
    print(('FAIL   ' if differences else 'ok     ') + label)
    for line in differences:
        print(f'    {line}')


def code_of(lines):
    return 1 if any(not line.endswith('\twarning') for line in lines) else 0


def ended(code, stderr):
    """The exit code, with what veslint said when it did not lint."""
    return code if code in (0, 1) else f'{code}: {stderr.strip()}'


# Each project as `eslint .` and `veslint .` lint it: the problems, their order, positions, fixes and
# suggestions.
told = json.loads(read('notices.json'))
for project in ['issue', 'languages', 'nested', 'directives', 'errors', 'options', 'json', 'shared', 'other', 'extensions']:
    expected = read(project, 'expected.txt').split('\n')[:-1]
    args = ['--config', 'rules.json'] if project == 'json' else []
    stdout, stderr, code = run([*args, '--fixes', '.'], os.path.join(here, project))
    check(f"CSS files: ESLint's problems in tests/css-lint/{project} ({len(expected)} lines)",
          (expected, in_order(stdout)), (told.get(project, []), notices(stderr)), (code_of(expected), ended(code, stderr)))

# Files given by name.
lines = []
for line in read('names.args').split('\n')[:-1]:
    project, *files = line.split()
    stdout, _, _ = run(['--config', 'eslint.config.mjs', '--fixes', *files], os.path.join(here, project))
    lines += [f'{project}: {one}' for one in in_order(stdout)]
check('CSS files: given by name, with the ones ESLint ignores', (read('names.txt').split('\n')[:-1], lines))

# A resolved configuration (--print-config, which the VS Code extension keeps) gives the same.
folder = os.path.join(here, 'languages')
saved = os.path.join(work, 'resolved.json')
printed, _, code = run(['--config', 'eslint.config.mjs', '--print-config', 'a.css', 'theme/b.css', 'script/e.css'], folder)
absolute = {**json.loads(printed), 'files': [{**f, 'path': os.path.join(folder, f['path'])} for f in json.loads(printed)['files']]} if code == 0 else {}
with open(saved, 'w', encoding='utf-8') as f:
    json.dump(absolute, f)
files = ['--fixes', 'a.css', 'theme/b.css', 'script/e.css']
check('CSS files: --print-config, and linting with what it prints',
      (run(['--config', 'eslint.config.mjs', *files], folder), run(['--config', saved, *files], folder)))

# --fix writes the files eslint --fix writes and tells what is left.
for project in ['fix', 'fix-shared']:
    copy = os.path.join(work, project)
    os.makedirs(copy)
    originals = sorted(name for name in os.listdir(os.path.join(here, project)) if name.endswith('css'))
    for name in originals:
        shutil.copy(os.path.join(here, project, name), copy)
    stdout, stderr, code = run(['--config', os.path.join(here, project, 'eslint.config.mjs'), '--fix', '--fixes', '.'], copy)
    left = read(project, 'fixed', 'expected.txt').split('\n')[:-1]
    pairs = [(left, in_order(stdout)), (code_of(left), ended(code, stderr))]
    for name in originals:
        with open(os.path.join(copy, name), encoding='utf-8', newline='') as f:
            pairs.append((read(project, 'fixed', name), f.read()))
    check(f'CSS files: --fix leaves the files and the problems eslint --fix leaves in tests/css-lint/{project}', *pairs)

# --rule runs a rule of @eslint/css on the .css files, and any other on the rest.
json_dir = os.path.join(here, 'json')
stdout, stderr, code = run(['--rule', 'css/no-important', '--no-config-lookup', 'a.css'], json_dir)
other = run(['--rule', 'no-debugger', '--no-config-lookup', 'a.css'], json_dir)
folder = run(['--rule', 'no-debugger', '--no-config-lookup', '.'], json_dir)
own = run(['--rule', 'css/no-important', '--no-config-lookup', 'off'], json_dir)
check('CSS files: --rule', (['a.css:1:16\tcss/no-important\tunexpectedImportant\tUnexpected !important flag found.'], in_order(stdout)),
      (True, other[2] == 2 and 'a.css: no-debugger is not a rule for CSS files' in other[1]),
      (['a.ts:1:1\tno-debugger\tunexpected\tUnexpected \'debugger\' statement.'], [line for line in in_order(folder[0]) if 'css/no-important' not in line]),
      (1, len(in_order(own[0]))))

# One that is for .css files and for the others runs on both; in a directory, on the .css files that the
# configuration lints as CSS, also where it is off.
mixed = os.path.join(work, 'mixed')
os.makedirs(mixed)
for name, text in {'a.css': 'a { width: 1.0px }\n', 'a.ts': 'export const a = 1.0;\n', 'tsconfig.json': '{ "files": ["a.ts"] }\n'}.items():
    with open(os.path.join(mixed, name), 'w') as f:
        f.write(text)
fraction = '\tunicorn/no-zero-fractions\tzero-fraction\tDon\'t use a zero fraction in the number.'
by_name = run(['--rule', 'unicorn/no-zero-fractions', '--no-config-lookup', 'a.css', 'a.ts'], mixed)
in_folder = run(['--rule', 'unicorn/no-zero-fractions', '--no-config-lookup', '.'], mixed)
in_project = run(['--rule', 'unicorn/no-zero-fractions', '.'], os.path.join(here, 'other'))
only_css = run(['--rule', 'unicorn/indent', '--no-config-lookup', 'a.css'], mixed)
not_css = run(['--rule', 'unicorn/indent', '--no-config-lookup', 'a.ts'], mixed)
check('CSS files: --rule with a rule of another plugin', ([f'a.css:1:13{fraction}', f'a.ts:1:19{fraction}'], in_order(by_name[0])),
      ([f'a.ts:1:19{fraction}'], in_order(in_folder[0])), ([f'a.css:1:13{fraction}', f'sub/b.css:1:13{fraction}'], in_order(in_project[0])), ([[], 0], [in_order(only_css[0]), only_css[2]]),
      (True, not_css[2] == 2 and 'a.ts: unicorn/indent is not a rule for TypeScript files' in not_css[1]))

# In a directory whose configuration gives the language to files of other names, on them too.
stdout, _, _ = run(['--rule', 'css/no-important', '--fixes', '.'], os.path.join(here, 'extensions'))
wanted = [line.removesuffix('\twarning') for line in read('extensions', 'expected.txt').split('\n') if '/no-important\t' in line]
check('CSS files: --rule on files of other extensions', (wanted, [line.removesuffix('\twarning') for line in in_order(stdout)]))

# A JSON configuration with such rules: the .css files have them where it turns on a rule that is for
# CSS alone, or says their language.
answers = []
for config in [{'rules': {'unicorn/no-zero-fractions': 'error'}},
               {'rules': {'unicorn/no-zero-fractions': 'error', 'unicorn/no-loss-of-precision': 'error'}},
               {'rules': {'unicorn/no-zero-fractions': 'error'}, 'overrides': [{'files': ['*.css'], 'language': 'css/css'}]}]:
    with open(os.path.join(mixed, 'rules.json'), 'w') as f:
        json.dump(config, f)
    answers.append(in_order(run(['--config', 'rules.json', '.'], mixed)[0]))
both = [f'a.css:1:13{fraction}', f'a.ts:1:19{fraction}']
check('CSS files: rules of other plugins in a JSON configuration', (both[1:], answers[0]), (both, answers[1]), (both, answers[2]))

# In a JSON configuration, the files of other extensions that an element of `overrides` gives the language
# to: the ones of a directory when it is not one for every file.
with open(os.path.join(mixed, 'b.pcss'), 'w') as f:
    f.write('a { color: red !important }\n')
found = '\tcss/no-important\tunexpectedImportant\tUnexpected !important flag found.'
answers = []
for files, given in [(['*.pcss'], '.'), (['**/*'], '.'), (['**/*'], 'b.pcss'), (['*.scss'], '.')]:
    with open(os.path.join(mixed, 'rules.json'), 'w') as f:
        json.dump({'rules': {'css/no-important': 'error'}, 'overrides': [{'files': files, 'language': 'css/css'}]}, f)
    answers.append([line for line in in_order(run(['--config', 'rules.json', given], mixed)[0]) if line.startswith('b.pcss:')])
only = [f'b.pcss:1:16{found}']
check('CSS files: other extensions in a JSON configuration', *zip([only, [], only, []], answers))

# With a configuration above, the rule has the options of it, whatever name the plugin has there.
stdout, _, _ = run(['--rule', 'css/relative-font-units', '--fixes', '.'], os.path.join(here, 'languages'))
wanted = [line for line in read('languages', 'expected.txt').split('\n') if '\tstyles/relative-font-units\t' in line]
check('CSS files: --rule with the options of the configuration', (wanted, [line for line in in_order(stdout) if 'relative-font-units' in line]))

# The server answers what the command line prints, and lints the text of a file that is not saved.
folder = os.path.join(here, 'directives')
names = sorted(name for name in os.listdir(folder) if name.endswith('.css'))
absolute = [os.path.join(folder, name) for name in names]
unsaved = '/* eslint css/no-important: "error" */\na { color: red !important; }\n'
requests = os.path.join(work, 'server.jsonl')
with open(requests, 'w', encoding='utf-8') as f:
    for request in [{'id': 1, 'files': absolute}, {'id': 2, 'files': absolute[:1], 'texts': {absolute[0]: unsaved}}, {'id': 3, 'files': absolute[:1]}]:
        f.write(json.dumps({'config': 'eslint.config.mjs', **request}) + '\n')
served = subprocess.run([sys.executable, os.path.join(root, 'tests/server_client.py'), veslint, folder, requests], env=env, capture_output=True, timeout=300)
answers = [json.loads(line) for line in served.stdout.decode('utf-8').split('\n') if line]


def as_answer(files):
    stdout, stderr, code = run(['--config', 'eslint.config.mjs', '--fixes', *files], folder)
    return [stdout.replace(folder, '<cwd>'), stderr.replace(folder, '<cwd>'), code]


got = [[answer['stdout'], answer['stderr'], answer['code']] for answer in answers]
changed = got[1][0].split('\n')[:-1] if len(got) == 3 else served.stderr.decode('utf-8', 'replace')
check('CSS files: --server answers what the command line prints, and lints the text it is given',
      (as_answer(absolute), got[0] if got else None), (as_answer(absolute[:1]), got[-1] if got else None),
      ([f'<cwd>{os.sep}{names[0]}:2:16\tcss/no-important\tunexpectedImportant\tUnexpected !important flag found.\tsuggestion\tremoveImportant\tRemove !important flag.\t53\t64\t\tend\t2\t26'], changed))

# And the text of one with another extension.
sheet = os.path.join(here, 'extensions', 'a.pcss')
with open(requests, 'w', encoding='utf-8') as f:
    f.write(json.dumps({'config': 'eslint.config.mjs', 'id': 1, 'files': [sheet], 'texts': {sheet: 'a { color: red !important; }\nb { }\n'}}) + '\n')
served = subprocess.run([sys.executable, os.path.join(root, 'tests/server_client.py'), veslint, os.path.join(here, 'extensions'), requests], env=env, capture_output=True, timeout=300)
answers = [json.loads(line) for line in served.stdout.decode('utf-8').split('\n') if line]
# The same text as extensions/a.css.
wanted = [line.replace('a.css:', f'<cwd>{os.sep}a.pcss:', 1) for line in read('extensions', 'expected.txt').split('\n') if line.startswith('a.css:')]
check('CSS files: --server lints the text of a file of another extension', (wanted, answers[0]['stdout'].split('\n')[:-1] if answers else served.stderr.decode('utf-8', 'replace')))

# The cache of resolved configurations (config_cache.v) knows the CSS files a resolution was for; a
# project without CSS in its configuration does not depend on the ones it has.
if os.name != 'nt':
    bun = os.path.join(work, 'bun')
    os.makedirs(bun)
    with open(os.path.join(bun, 'bun'), 'w') as f:
        f.write('#!/bin/sh\necho "the bun of the test ran" >&2\nexit 3\n')
    os.chmod(os.path.join(bun, 'bun'), 0o755)
    without_bun = {'PATH': bun + os.pathsep + os.environ['PATH']}
    plugin = os.path.join(root, 'build/upstream/css-deps/node_modules/@eslint/css/dist/index.js')
    parts = {
        'css': "{ files: ['**/*.{css,pcss}'], plugins: { css }, language: 'css/css', rules: { 'css/no-empty-blocks': 'error' } }, ",
        'none': '',
    }
    problems = {}
    for name, part in parts.items():
        project = os.path.join(work, name)
        os.makedirs(os.path.join(project, 'node_modules'))
        os.makedirs(os.path.join(project, 'styles'))
        texts = {
            'eslint.config.mjs': f"import css from {json.dumps(plugin)};\nexport default [{part}{{ files: ['**/*.ts'], rules: {{ 'no-debugger': 'error' }} }}];\n",
            'tsconfig.json': '{ "files": ["a.ts"] }\n',
            'a.ts': 'debugger;\n',
            'a.css': 'a { }\n',
        }
        for file, text in texts.items():
            with open(os.path.join(project, file), 'w') as f:
                f.write(text)
        first = run(['.'], project, VESLINT_CONFIG_CACHE='1')
        again = run(['.'], project, VESLINT_CONFIG_CACHE='1', **without_bun)
        with open(os.path.join(project, 'styles', 'b.css'), 'w') as f:
            f.write('b { }\n')
        new = run(['.'], project, VESLINT_CONFIG_CACHE='1', **without_bun)
        problems[name] = [len(in_order(first[0])), again == first, new == first, new[2]]
        # Now one of another extension.
        first = run(['.'], project, VESLINT_CONFIG_CACHE='1')
        with open(os.path.join(project, 'styles', 'c.pcss'), 'w') as f:
            f.write('b { }\n')
        new = run(['.'], project, VESLINT_CONFIG_CACHE='1', **without_bun)
        problems[name] += [len(in_order(first[0])), new == first, new[2]]
    check('CSS files: the cache of resolved configurations', ([2, True, False, 2, 3, False, 2], problems['css']), ([1, True, True, 1, 1, True, 1], problems['none']))

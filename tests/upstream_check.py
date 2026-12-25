#!/usr/bin/env python3
"""upstream_check.py VESLINT FIXTURES CONFIGS [--lines OUT] [rule...]: runs typescript-eslint's own
tests of the ported rules (tests/rules/<rule>/upstream.json, see tests/upstream/README.md) on
veslint, the way RuleTester runs them. Every case goes through one `VESLINT --server`: its code is
the text of its file in the fixtures directory FIXTURES (prepared by tests/upstream/setup.sh), the
rule runs with the options of the case, and the configurations go to the directory CONFIGS. As in
upstream, where each test file runs in a process of its own, the texts the cases of one test file
gave the fixtures are forgotten before the next test file.

What each case expects is checked as RuleTester checks it:
- a valid case has no problem;
- an invalid case has as many problems as its errors, each with the messageId, the message (as
  written, or built from the data and meta.messages), the line, the column, where it ends
  (endLine and endColumn) and the suggestions
  (messageId, description and the text each one leaves) the test gives;
- the fixes leave the output the test gives, pass after pass, applied as ESLint's SourceCodeFixer
  applies them (ranges in UTF-16 units).

The cases listed for veslint in tests/upstream/known.txt must fail; any other failure, or a listed
case that passes, makes the exit code 1. With --lines, veslint's output lines (with --fixes, the id
of the case in the place of the file path) go to OUT, for tests/rules/reference.sh. Without rules,
every rule with an upstream.json runs."""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BOM = '﻿'
# The package of eslint-plugin-svelte in its clone: its tests ran in that directory, on the files of
# tests/fixtures/rules (tests/rules/svelte/eslint_run.mjs).
SVELTE_PACKAGE = 'build/upstream/svelte/packages/eslint-plugin-svelte'
PLACEHOLDER = re.compile(r'\{\{([^{}]+?)\}\}')


def placed(value, root, code=False):
    """A value of the cases of eslint-plugin-import-x with the fixtures directory ROOT in place of
    `<root>`: as a path of the system, and with `/` in the code (`\\` escapes in its strings)."""
    if isinstance(value, dict):
        return {k: placed(v, root, code or k in ('code', 'output')) for k, v in value.items()}
    if isinstance(value, list):
        return [placed(v, root, code) for v in value]
    if not isinstance(value, str):
        return value
    sep = '/' if code else os.sep
    return re.sub(r'<root>([\w./@-]*)', lambda m: root.replace(os.sep, sep) + m[1].replace('/', sep), value)


def test_file_of(case_id):
    """The test file a case comes from: its id without the case and the run
    (`<file>[/r<n>]/<v|i><n>`)."""
    parts = case_id.split('/')[:-1]
    if parts and re.fullmatch(r'r\d+', parts[-1]):
        parts = parts[:-1]
    return '/'.join(parts)


def js_string(value):
    if value is True:
        return 'true'
    if value is False:
        return 'false'
    if value is None:
        return 'null'
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def interpolate(text, data):
    """ESLint's interpolate: {{ name }} is the value of name in data, when data has it."""
    def replace(match):
        term = match.group(1).strip()
        return js_string(data[term]) if term in data else match.group(0)
    return PLACEHOLDER.sub(replace, text)


def unescape(text):
    """The inverse of the escaping of veslint's output fields (\\\\, \\n, \\r, \\t)."""
    out = []
    i = 0
    while i < len(text):
        if text[i] == '\\' and i + 1 < len(text):
            out.append({'\\': '\\', 'n': '\n', 'r': '\r', 't': '\t'}.get(text[i + 1], '\\' + text[i + 1]))
            i += 2
        else:
            out.append(text[i])
            i += 1
    return ''.join(out)


def parse_line(line, prefix):
    """A line of `veslint --fixes`: position, rule, messageId, message, then the fix and the
    suggestions, each a range in UTF-16 units and a text, where the problem ends, and `warning` last
    for a problem of severity 1."""
    head, rule, message_id, message, *rest = line.split('\t')
    line_number, column = head[len(prefix):].split(':')
    finding = {'line': int(line_number), 'column': int(column), 'rule': rule, 'messageId': message_id,
               'message': unescape(message).replace(os.sep, '/') if rule == 'svelte/valid-style-parse' else unescape(message), 'fix': None, 'suggestions': [], 'endLine': None,
               'endColumn': None, 'severity': 2}
    i = 0
    while i < len(rest):
        if rest[i] == 'fix':
            finding['fix'] = (int(rest[i + 1]), int(rest[i + 2]), unescape(rest[i + 3]))
            i += 4
        elif rest[i] == 'suggestion':
            finding['suggestions'].append({'messageId': rest[i + 1], 'desc': unescape(rest[i + 2]),
                                           'fix': (int(rest[i + 3]), int(rest[i + 4]), unescape(rest[i + 5]))})
            i += 6
        elif rest[i] == 'end':
            finding['endLine'], finding['endColumn'] = int(rest[i + 1]), int(rest[i + 2])
            i += 3
        elif rest[i] == 'warning' and i == len(rest) - 1:
            finding['severity'] = 1
            i += 1
        else:
            raise ValueError(f'unexpected field {rest[i]!r} in {line!r}')
    return finding


def utf16(text):
    return text.encode('utf-16-le', 'surrogatepass')


def apply_fixes(code, fixes):
    """ESLint's SourceCodeFixer.applyFixes: the fixes in the order of their ranges, each one that
    does not overlap the ones before."""
    bom = BOM if code.startswith(BOM) else ''
    text = utf16(code[len(bom):])
    out = utf16(bom)
    last = None
    for start, end, fix_text in sorted(fixes, key=lambda fix: (fix[0], fix[1])):
        if (last is not None and last >= start) or start > end:
            continue
        if start < 0 <= end or (start == 0 and fix_text.startswith(BOM)):
            out = b''
        out += text[2 * (0 if last is None else max(0, last)):2 * max(0, start)] + utf16(fix_text)
        last = end
    out += text[2 * (0 if last is None else max(0, last)):]
    return out.decode('utf-16-le', 'surrogatepass')


class Server:
    def __init__(self, veslint, cwd=ROOT):
        # RuleTester's linting is not a single run of typescript-estree.
        self.process = subprocess.Popen([veslint, '--server'], cwd=cwd, stdin=subprocess.PIPE,
                                        stdout=subprocess.PIPE, text=True, encoding='utf-8', bufsize=1,
                                        env={**os.environ, 'TSESTREE_SINGLE_RUN': 'false'})
        self.next_id = 0

    def request(self, request):
        self.next_id += 1
        request['id'] = self.next_id
        self.process.stdin.write(json.dumps(request) + '\n')
        self.process.stdin.flush()
        return json.loads(self.process.stdout.readline())

    def close(self):
        self.process.stdin.close()
        return self.process.wait()


class Runner:
    def __init__(self, veslint, fixtures, configs):
        self.veslint = veslint
        self.servers = {}
        self.fixtures = fixtures
        self.configs = configs
        self.served = set()
        self.test_file = None
        # The languageOptions of every case of the rule (upstream.json's own), under the case's.
        self.defaults = {}

    def server_for(self, rule, case=None):
        """The server a rule's cases run on. eslint-plugin-vue's ran in the root of its clone
        (tests/rules/vue/eslint_run.mjs), where its wrapper rules find @stylistic/eslint-plugin (a
        wrapper rule takes the rule of ESLint Stylistic it resolves from the current directory,
        ESLint core's otherwise): veslint runs them from there too. eslint-plugin-svelte's ran in
        its package's directory (tests/rules/svelte/eslint_run.mjs), where the routes of SvelteKit
        of their configurations are."""
        if rule.startswith('vue/'):
            # Without the clone, what it resolves comes from tests/oracles/setup.sh's vue-deps.
            clone = os.path.join(ROOT, 'build/upstream/vue')
            cwd = os.path.realpath(clone if os.path.isdir(clone) else clone + '-deps')
        elif rule.startswith('svelte/'):
            cwd = os.path.realpath(os.path.join(ROOT, SVELTE_PACKAGE))
        elif rule.startswith('import-x/'):
            # As directoryOf of tests/rules/import_x_plugin.mjs.
            cwd = '/' if os.path.isabs(case['file']) else os.path.join(self.fixtures, 'repo') if case['file'].startswith('repo/') else self.fixtures
        elif rule in ('unicorn/no-missing-local-resource', 'unicorn/filename-case'):
            # The fixtures are in no Git repository: the first rule takes the current directory for
            # the project's; the second checks the directories under it. That is the `cwd` of the
            # Linter in tests/rules/upstream_eslint.mjs.
            cwd = self.fixtures
        else:
            cwd = ROOT
        if cwd not in self.servers:
            self.servers[cwd] = Server(self.veslint, cwd)
        return self.servers[cwd]

    def config_path(self, rule, case, defaults=None):
        # A case of eslint-plugin-unicorn in the language of @eslint/css has none of the
        # languageOptions of the others.
        css = case.get('language') == 'css/css'
        defaults = {} if css else defaults or {}
        language = {**defaults, **case.get('languageOptions', {})}
        if 'globals' in defaults or 'globals' in case.get('languageOptions', {}):
            language['globals'] = {**defaults.get('globals', {}), **case.get('languageOptions', {}).get('globals', {})}
        if case.get('parserOptions'):
            language['parserOptions'] = case['parserOptions']
        if rule.startswith(('vue/', 'svelte/')):
            # veslint's parser of .vue files is vue-eslint-parser with typescript-eslint's parser
            # (tests/rules/vue/upstream_ts.mjs converts the cases to it), and that of .svelte files
            # svelte-eslint-parser with it (tests/rules/svelte/upstream_ts.mjs): the case names them.
            parser_options = {k: v for k, v in language.get('parserOptions', {}).items() if k != 'parser'}
            if case.get('via') == 'project':
                parser_options['project'] = [os.path.join(self.fixtures, case['tsconfig'])]
            else:
                # Without `project` ESLint's parser has no program: the rules that read the types
                # when there is one (isExhaustiveSwitch, the props of a type) do not.
                parser_options['projectService'] = False
            language.pop('parser', None)
            language['parserOptions'] = parser_options
        # eslint-plugin-unicorn reads the types only when the parser has a program
        # (withTypeInformation), which a case has with `via` alone: the others say there is none;
        # so does @marcrock22/eslintcf's prefer-at (getParserServices(context, true)), and so does
        # eslint-plugin-regexp's type tracker (its checker only with a program).
        if rule.startswith(('unicorn/', 'marcrock/', 'regexp/')) and not case.get('via') and not css:
            language['parserOptions'] = {**language.get('parserOptions', {}), 'projectService': False}
        # eslint-plugin-unicorn's tests (ESLint's RuleTester through eslint-ava-rule-tester) do not
        # report unused disable directives, nor do eslint-plugin-svelte's (ESLint 10's RuleTester
        # verifies with a config array of its own, without the default `linterOptions`: a case's
        # `// eslint-disable-next-line prefer-template` is not reported as unused), nor do
        # @eslint-community/eslint-plugin-eslint-comments' (ESLint 10's RuleTester), nor do those of
        # the React plugins and of @eslint/css.
        report = 0 if rule.startswith(('unicorn/', 'css/', 'svelte/', '@eslint-community/eslint-comments/', 'react/', 'react-hooks/', 'jsx-a11y/')) else 1
        # A case of eslint-plugin-vue's and eslint-plugin-react's tests may test another rule
        # (jsx-uses-vars' run no-unused-vars).
        tested = case.get('rule', rule) if rule.startswith(('vue/', 'react/')) else rule
        # ESLint's RuleTester turns the rule on as a warning (severity 1): every line says so with
        # its `warning` field (and a report without a messageId in its place too: svelte/block-lang,
        # svelte/no-target-blank), which tests/rules/reference.sh compares for the tests of
        # eslint-plugin-vue and eslint-plugin-svelte, run by ESLint's RuleTester.
        severity = 'warn' if rule.startswith(('svelte/', 'vue/')) else 'error'
        # The linterOptions of a case (`noInlineConfig`) under those.
        config = {'languageOptions': language, 'linterOptions': {'reportUnusedDisableDirectives': report, **case.get('linterOptions', {})},
                  'rules': {tested: [severity, *case.get('options', [])]}}
        if css:
            config['language'] = 'css/css'
        # The shared settings of the case (eslint-plugin-perfectionist's tests set `settings`).
        if case.get('settings'):
            config['settings'] = case['settings']
        # The keys as the case has them: the order of an option's is that of unicorn/string-content's
        # patterns.
        text = json.dumps(config)
        path = os.path.join(self.configs, hashlib.sha1(text.encode()).hexdigest()[:16] + '.json')
        if not os.path.exists(path):
            with open(path, 'w', encoding='utf-8') as f:
                f.write(text)
        return path

    def lint_config_path(self, lint):
        """The configuration of a lint of an `it` block (tests/rules/vue/upstream_ts.mjs): its rules
        and languageOptions, without the parsers, the plugins and the processor (veslint's .vue
        files are read with vue-eslint-parser and typescript-eslint's parser, and
        vue/comment-directive applies the vue/vue processor's postprocess)."""
        language = {k: v for k, v in lint['config'].get('languageOptions', {}).items() if k != 'parser'}
        language['parserOptions'] = {k: v for k, v in language.get('parserOptions', {}).items() if k != 'parser'}
        config = {'languageOptions': language, 'rules': lint['config'].get('rules', {})}
        if 'linterOptions' in lint['config']:
            config['linterOptions'] = lint['config']['linterOptions']
        text = json.dumps(config, sort_keys=True)
        path = os.path.join(self.configs, hashlib.sha1(text.encode()).hexdigest()[:16] + '.json')
        if not os.path.exists(path):
            with open(path, 'w', encoding='utf-8') as f:
                f.write(text)
        return path

    def lint_whole(self, rule, lint, code=None):
        """veslint's answer for a lint of RULE's tests, on its code or on CODE: (exit code, file,
        lines, stderr)."""
        file = os.path.join(self.fixtures, lint['filename'])
        self.served.add(file)
        answer = self.server_for(rule).request({'config': self.lint_config_path(lint), 'project': '', 'files': [file],
                                      'texts': {file: lint['code'] if code is None else code}, 'fixes': True})
        lines = answer['stdout'].split('\n')
        if lines and lines[-1] == '':
            lines.pop()
        return answer['code'], file, lines, answer['stderr']

    def start_case(self, case):
        test_file = test_file_of(case['id'])
        if test_file != self.test_file:
            if self.served:
                for server in self.servers.values():
                    server.request({'forget': sorted(self.served)})
                self.served.clear()
            self.test_file = test_file

    def project_of(self, case, file):
        """The tsconfig the case is linted with. An `allowDefaultProject` file of the project
        service (`via: default`) is a program of its own, with the options of `defaultProject`: a
        tsconfig next to that one that extends it and has only the file."""
        tsconfig = os.path.join(self.fixtures, case['tsconfig'])
        if case.get('via') != 'default':
            return tsconfig
        directory = os.path.dirname(tsconfig)
        relative = os.path.relpath(file, directory)
        path = os.path.join(directory, f'tsconfig.default-{hashlib.sha1(relative.encode()).hexdigest()[:12]}.json')
        if not os.path.exists(path):
            with open(path, 'w', encoding='utf-8') as f:
                json.dump({'extends': './' + os.path.basename(tsconfig), 'files': [relative], 'include': []}, f)
        return path

    def lint(self, rule, case, code):
        """veslint's answer for the case with this code: (exit code, lines, stderr)."""
        base = os.path.join(self.fixtures, case.get('root', ''))
        file = os.path.join(self.fixtures, case['file']) if case.get('tsconfig') else os.path.join(base, case['file'])
        tsconfig = case.get('tsconfig')
        self.served.add(file)
        answer = self.server_for(rule, case).request({'config': self.config_path(rule, case, self.defaults),
                                      'project': self.project_of(case, file) if tsconfig else os.path.join(self.fixtures, 'tsconfig.json') if rule.startswith('import-x/') else '',
                                      'files': [file], 'texts': {file: code}, 'fixes': True})
        # Lines end with \n alone: str.splitlines would also split at a U+2028 of a fix.
        lines = answer['stdout'].split('\n')
        if lines and lines[-1] == '':
            lines.pop()
        return answer['code'], file, lines, answer['stderr']


def check_project(veslint, fixtures, configs, project):
    """A project the upstream test lints on disk (`projects` of upstream.json, from the
    `lintProject` of @slipher/eslint-plugin's tests): written as that test writes it (its
    tsconfig.json, its files, seyfert linked into its node_modules), linted by the command line with
    its rules, and veslint's problems in each file must be those ESLint gave."""
    root = os.path.join(configs, 'projects', project['id'])
    if os.path.exists(root):
        shutil.rmtree(root)
    os.makedirs(os.path.join(root, 'node_modules'))
    os.symlink(os.path.realpath(os.path.join(fixtures, 'node_modules/seyfert')), os.path.join(root, 'node_modules/seyfert'))
    with open(os.path.join(root, 'tsconfig.json'), 'w', encoding='utf-8') as f:
        json.dump(project['tsconfig'], f)
    for name, text in project['files'].items():
        os.makedirs(os.path.dirname(os.path.join(root, name)), exist_ok=True)
        with open(os.path.join(root, name), 'w', encoding='utf-8') as f:
            f.write(text)
    with open(os.path.join(root, 'veslint.config.json'), 'w', encoding='utf-8') as f:
        json.dump({'rules': project['rules']}, f)
    run = subprocess.run([veslint, '--config', 'veslint.config.json', '--project', 'tsconfig.json', *project['files']],
                         cwd=root, capture_output=True, text=True, encoding='utf-8')
    if run.returncode > 1:
        return [f'veslint exited with {run.returncode}: {run.stderr.strip()}']
    got = {name: [] for name in project['files']}
    for line in run.stdout.splitlines():
        head, rule, message_id, message, *_ = line.split('\t')
        file, line_number, column = head.rsplit(':', 2)
        got.setdefault(file, []).append({'ruleId': rule, 'messageId': message_id, 'message': unescape(message),
                                         'line': int(line_number), 'column': int(column)})
    problems = []
    for result in project['results']:
        wanted = [{key: m.get(key) for key in ('ruleId', 'messageId', 'message', 'line', 'column')} for m in result['messages']]
        if got.get(result['file'], []) != wanted:
            problems.append(f"{result['file']}: veslint gives {json.dumps(got.get(result['file'], []))}, ESLint {json.dumps(wanted)}")
    return problems


def check_lint(runner, rule, lint):
    """A lint of an `it` block (eslint-plugin-vue's comment-directive, with the vue/vue processor):
    veslint's problems must be ESLint's, all of them and in order (rule, messageId when ESLint gives
    one, message, line, column, end). A lint with `fix` is ESLint's with fix: true, as
    Linter.verifyAndFix: up to 10 passes of fixes, then the problems no pass fixed and the output."""
    text = lint['code']
    passes = 0
    while True:
        code, file, out, stderr = runner.lint_whole(rule, lint, text)
        if code > 1:
            return [f'veslint exited with {code}: {stderr.strip()}']
        prefix = file + ':'
        findings = [parse_line(line, prefix) for line in out if line.startswith(prefix)]
        # Each pass lints the text the last left; the problems are those of the last lint (the
        # fixes of a pass that applies none leave all its problems).
        if not lint.get('fix') or passes == 10:
            break
        fixed = apply_fixes(text, [f['fix'] for f in findings if f['fix']])
        if fixed == text:
            break
        text = fixed
        passes += 1
    keys = ('ruleId', 'severity', 'messageId', 'message', 'line', 'column', 'endLine', 'endColumn')
    got = [{'ruleId': None if f['rule'] == 'eslint' else f['rule'], 'severity': f['severity'], 'messageId': f['messageId'],
            'message': f['message'], 'line': f['line'], 'column': f['column'], 'endLine': f['endLine'],
            'endColumn': f['endColumn']} for f in findings]
    wanted = [{key: m.get(key) for key in keys} for m in lint['messages']]
    # A problem without a messageId (an unused disable directive) is compared without it.
    got = [{**g, 'messageId': g['messageId'] if w['messageId'] is not None else None} for g, w in zip(got, wanted)] + got[len(wanted):]
    problems = []
    if got != wanted:
        problems.append(f'veslint gives {json.dumps(got)}, ESLint {json.dumps(wanted)}')
    if 'output' in lint and lint['output'] != text:
        problems.append(f'veslint fixes it to {json.dumps(text)}, ESLint to {json.dumps(lint["output"])}')
    return problems


def fix_passes(lint, code, findings, max_passes=10):
    """The outputs of RuleTester's passes of fixes: at most 10 (typescript-eslint's RuleTester; ESLint's,
    for its core rules, makes one), each on the text the last left."""
    outputs = []
    pass_number = 1
    while findings:
        fixes = [f['fix'] for f in findings if f['fix']]
        new = apply_fixes(code, fixes)
        if new == code:
            break
        code = new
        outputs.append(code)
        if not fixes or pass_number >= max_passes:
            break
        pass_number += 1
        findings = lint(code)
    return outputs


def max_passes_of(rule):
    """The passes of fixes of the RuleTester of the rule's tests: typescript-eslint's (also for
    @slipher/eslint-plugin, @marcrock22/eslintcf and eslint-plugin-import-x) makes up to 10; ESLint's, which ESLint core and eslint-plugin-unicorn
    (through eslint-ava-rule-tester) use, one; eslint-vitest-rule-tester's createRuleTester, which
    eslint-plugin-perfectionist uses, the first and up to 11 more; eslint-snapshot-rule-tester's
    SnapshotRuleTester, which eslint-plugin-regexp uses, up to 10 (Linter#verifyAndFix)."""
    if rule.startswith('perfectionist/'):
        return 12
    # eslint-plugin-vue's and eslint-plugin-svelte's tests run ESLint's own RuleTester.
    if rule.startswith(('vue/', 'svelte/')):
        return 1
    return 10 if rule.startswith(('@typescript-eslint/', 'seyfert/', 'marcrock/', 'regexp/', 'import-x/')) else 1


def check(case, messages, findings, outputs, last_output=False):
    problems = []
    if case['kind'] == 'valid':
        if findings:
            problems.append(f"valid, but {len(findings)} problem(s): {', '.join(f['messageId'] for f in findings)}")
        return problems
    # An invalid case of @stylistic's tests (eslint-vitest-rule-tester) may give only its output:
    # it expects at least one problem.
    if 'errors' not in case:
        if not findings:
            problems.append('no problem, expected at least one')
        errors = []
    else:
        errors = case['errors']
        count = errors if isinstance(errors, int) else len(errors)
        if len(findings) != count:
            problems.append(f'{len(findings)} problem(s), expected {count}')
    if not isinstance(errors, int):
        for i, (expected, found) in enumerate(zip(errors, findings)):
            if isinstance(expected, str):
                if found['message'] != expected:
                    problems.append(f'error {i}: message {found["message"]!r}, expected {expected!r}')
                continue
            if 'messageId' in expected and found['messageId'] != expected['messageId']:
                problems.append(f'error {i}: messageId {found["messageId"]}, expected {expected["messageId"]}')
            # Half of a surrogate pair is printed as U+FFFD (tests/eslint_lines.py).
            wanted = re.sub('[\ud800-\udfff]', '\ufffd', expected.get('message') or '')
            if 'message' in expected and found['message'] != wanted:
                problems.append(f'error {i}: message {found["message"]!r}, expected {wanted!r}')
            if 'data' in expected and expected.get('messageId') in messages:
                wanted = interpolate(messages[expected['messageId']], expected['data'])
                if found['message'] != wanted:
                    problems.append(f'error {i}: message {found["message"]!r}, the data expect {wanted!r}')
            for key in ('line', 'column', 'endLine', 'endColumn'):
                if key in expected and found[key] != expected[key]:
                    problems.append(f'error {i}: {key} {found[key]}, expected {expected[key]}')
            if 'suggestions' in expected:
                wanted_suggestions = expected['suggestions'] or []
                # A number (RuleTester of ESLint 10) is how many suggestions the error has.
                if isinstance(wanted_suggestions, int):
                    wanted_suggestions = [{}] * wanted_suggestions
                if len(found['suggestions']) != len(wanted_suggestions):
                    problems.append(f'error {i}: {len(found["suggestions"])} suggestion(s), expected {len(wanted_suggestions)}')
                for j, (want, got) in enumerate(zip(wanted_suggestions, found['suggestions'])):
                    if 'messageId' in want and got['messageId'] != want['messageId']:
                        problems.append(f'error {i} suggestion {j}: messageId {got["messageId"]}, expected {want["messageId"]}')
                    if 'desc' in want and got['desc'] != want['desc']:
                        problems.append(f'error {i} suggestion {j}: desc {got["desc"]!r}, expected {want["desc"]!r}')
                    if 'data' in want and want.get('messageId') in messages:
                        desc = interpolate(messages[want['messageId']], want['data'])
                        if got['desc'] != desc:
                            problems.append(f'error {i} suggestion {j}: desc {got["desc"]!r}, the data expect {desc!r}')
                    if 'output' in want:
                        output = apply_fixes(case['code'], [got['fix']])
                        if output != want['output']:
                            problems.append(f'error {i} suggestion {j}: output {output!r}, expected {want["output"]!r}')
    if 'output' in case:
        output = case['output']
        if output is None:
            if outputs and outputs[0] != case['code']:
                problems.append('fixed, but the test expects no fix')
        elif isinstance(output, str) and last_output:
            # eslint-vitest-rule-tester's createRuleTester checks the text the last pass leaves.
            final = outputs[-1] if outputs else case['code']
            if final != output:
                problems.append(f'output {final!r}, expected {output!r}')
        elif isinstance(output, str):
            if outputs != [output]:
                problems.append(f'output {outputs!r}, expected {[output]!r}')
        elif outputs != output:
            problems.append(f'outputs {outputs!r}, expected {output!r}')
    return problems


def known_cases(tool):
    known = {}
    with open(os.path.join(ROOT, 'tests/upstream/known.txt'), encoding='utf-8') as f:
        for line in f:
            if line.strip() and not line.startswith('#'):
                who, case_id, reason = line.rstrip('\n').split('\t', 2)
                if who == tool:
                    known[case_id] = reason
    return known


def known_key(rule, case_id, known):
    """The id a case has in known.txt: a case of a vue/* rule is listed with the rule's prefix
    (`vue/no-restricted-syntax/i1`), as its id without it may also be the id of a case of the rule
    of ESLint core of the same name (`no-dupe-keys/v14` is one in both, with other code); so is a
    case of a svelte/* rule. An id without the prefix is the core rule's only."""
    for prefix in ('vue/', 'svelte/'):
        if rule.startswith(prefix):
            return prefix + case_id
    return case_id


def main():
    args = sys.argv[1:]
    lines_out = None
    if '--lines' in args:
        i = args.index('--lines')
        lines_out = args[i + 1]
        del args[i:i + 2]
    veslint, fixtures, configs = (os.path.abspath(a) for a in args[:3])
    # A rule is named by its id, the path of its directory in tests/rules
    # (`@typescript-eslint/await-thenable`).
    rules = args[3:] or sorted(os.path.relpath(d, os.path.join(ROOT, 'tests/rules'))
                               for d, _, files in os.walk(os.path.join(ROOT, 'tests/rules')) if 'upstream.json' in files)
    os.makedirs(configs, exist_ok=True)
    known = known_cases('veslint')
    runner = Runner(veslint, os.path.realpath(fixtures), configs)
    all_lines = []
    unexpected = 0
    failing = set()
    checked = set()
    total = 0
    for rule in rules:
        # eslint-plugin-vue's and eslint-plugin-svelte's cases as veslint runs them, TypeScript only
        # (tests/rules/vue/upstream_ts.mjs, tests/rules/svelte/upstream_ts.mjs).
        vue = rule.startswith('vue/')
        converted = vue or rule.startswith('svelte/')
        with open(os.path.join(ROOT, 'tests/rules', rule, 'upstream.ts.json' if converted else 'upstream.json'), encoding='utf-8') as f:
            text = f.read()
        # The cases of eslint-plugin-import-x write the fixtures directory `<root>`, and
        # so do their lines (--lines).
        import_x = rule.startswith('import-x/')
        data = json.loads(text)
        if import_x:
            data = placed(data, runner.fixtures)
        messages = data['messages']
        runner.defaults = data.get('languageOptions', {})
        cases = [c for c in data['cases'] if not c.get('skip')]
        if rule == 'import-x/no-absolute-path' and os.name == 'nt':
            # What its fix writes for a file of `/foo` is of a system whose paths start with `/`.
            cases = [c for c in cases if not c['file'].startswith('/')]
        if vue:
            # The file of a case in the fixtures of tests/upstream/vue/setup.sh.
            for case in cases:
                if case.get('via') != 'project':
                    case['file'] = re.sub(r'^<cwd>/', '', case['filename'])
        failed = 0
        for case in cases:
            key = known_key(rule, case['id'], known)
            checked.add(key)
            runner.start_case(case)
            code, file, out, stderr = runner.lint(rule, case, case['code'])
            if code > 1 or stderr.startswith('veslint: '):
                problems = [f'veslint exited with {code}: {stderr.strip()}']
                findings = []
            else:
                prefix = file + ':'
                findings = [parse_line(line, prefix) for line in out if line.startswith(prefix)]
                all_lines.extend(case['id'] + ':' + (line[len(prefix):].replace(runner.fixtures, '<root>') if import_x else line[len(prefix):])
                                 for line in out if line.startswith(prefix))

                def relint(text, case=case):
                    _, _, lines, _ = runner.lint(rule, case, text)
                    return [parse_line(line, prefix) for line in lines if line.startswith(prefix)]

                # After the passes, the file keeps the text the last one left, as in RuleTester
                # and in tests/rules/upstream_eslint.mjs.
                outputs = fix_passes(relint, case['code'], findings, max_passes_of(rule)) if case['kind'] == 'invalid' and 'output' in case else []
                # The snapshots of eslint-plugin-regexp's tests hold the text the last pass leaves,
                # as eslint-vitest-rule-tester checks it for eslint-plugin-perfectionist.
                problems = check(case, messages, findings, outputs, rule.startswith(('perfectionist/', 'regexp/')))
            if problems:
                failing.add(key)
                if key not in known:
                    failed += 1
                    unexpected += 1
                    print(f"  {case['id']}: " + '\n    '.join(problems))
        projects = data.get('projects', [])
        for project in projects:
            checked.add(project['id'])
            problems = check_project(veslint, fixtures, configs, project)
            if problems:
                failing.add(project['id'])
                if project['id'] not in known:
                    failed += 1
                    unexpected += 1
                    print(f"  {project['id']}: " + '\n    '.join(problems))
        lints = data.get('lints', [])
        for lint in lints:
            checked.add(lint['id'])
            runner.start_case(lint)
            problems = check_lint(runner, rule, lint)
            if problems:
                failing.add(lint['id'])
                if lint['id'] not in known:
                    failed += 1
                    unexpected += 1
                    print(f"  {lint['id']}: " + '\n    '.join(problems))
        count = len(cases) + len(projects) + len(lints)
        total += count
        status = 'ok    ' if failed == 0 else 'FAIL  '
        print(f'{status}{rule}: {count - failed} of {count} cases as the upstream test expects')
    # Only the ids of the cases checked here: a rule of ESLint core and one of a plugin may have the
    # same name (`prefer-spread`, `unicorn/prefer-spread`), and so the same ids for other cases.
    stale = [case_id for case_id in known if case_id in checked and case_id not in failing]
    for case_id in stale:
        print(f'  {case_id} is listed in tests/upstream/known.txt but passes')
    if lines_out:
        with open(lines_out, 'w', encoding='utf-8') as f:
            f.write(''.join(line + '\n' for line in all_lines))
    if any([server.close() != 0 for server in runner.servers.values()]):
        print('veslint --server did not exit cleanly')
        unexpected += 1
    listed = len([case_id for case_id in failing if case_id in known])
    print(f'{total} cases; {unexpected} unexpected failure(s); {listed} known difference(s) (tests/upstream/known.txt)')
    sys.exit(1 if unexpected or stale else 0)


if __name__ == '__main__':
    main()

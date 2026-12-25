module rules

import json2
import os
import time

// Port of the `unicorn/expiring-todo-comments` rule of eslint-plugin-unicorn 81.0.2, with its options.
// Its versions are compared with the port of semver of vue_semver.v, and what tells a pull request
// from another build is ci-info 4.5.0 (unetc_is_pull_request), as in the package.

const unetc_messages = {
	'unicorn/avoidMultipleDates':           'Avoid using multiple expiration dates: {{expirationDates}}. {{message}}'
	'unicorn/expiredTodo':                  'Past due date: {{expirationDate}}. {{message}}'
	'unicorn/reachedPackageVersion':        'Past due package version: {{comparison}}. {{message}}'
	'unicorn/avoidMultiplePackageVersions': 'Avoid using multiple package versions: {{versions}}. {{message}}'
	'unicorn/havePackage':                  'Due since {{package}} was installed. {{message}}'
	'unicorn/dontHavePackage':              'Due since {{package}} was removed. {{message}}'
	'unicorn/versionMatches':               'Due since package version matched: {{comparison}}. {{message}}'
	'unicorn/peerVersionMatches':           'Due since peer dependency version matched: {{comparison}}. {{message}}'
	'unicorn/unsupportedCatalogProtocol':   'Cannot check {{dependencyType}} version because {{package}} uses the unsupported `catalog:` protocol. {{message}}'
	'unicorn/engineMatches':                'Due since Node.js version matched: {{comparison}}. {{message}}'
	'unicorn/removeWhitespaces':            "Avoid using whitespace on TODO argument. On '{{original}}' use '{{fix}}'. {{message}}"
	'unicorn/missingAtSymbol':              "Missing '@' on TODO argument. On '{{original}}' use '{{fix}}'. {{message}}"
	'unexpectedComment':                    "Unexpected '{{matchedTerm}}': '{{comment}}'."
}

const unetc_version_source = r'\d+(?:\.\d+){0,2}(?:-[\d\-a-z]+(?:\.[\d\-a-z]+)*)?(?:\+[\d\-a-z]+(?:\.[\d\-a-z]+)*)?'

// The properties every object has (`packageDependencies['constructor']`).
const unetc_object_properties = ['__defineGetter__', '__defineSetter__', '__lookupGetter__',
	'__lookupSetter__', '__proto__', 'constructor', 'hasOwnProperty', 'isPrototypeOf',
	'propertyIsEnumerable', 'toLocaleString', 'toString', 'valueOf']

// ---- ci-info

enum UnetcCiKind {
	set          // `"env": "CIRRUS"`: the variable is not empty
	any          // `{"any": ["A", "B"]}`: one of the variables is not empty
	equals       // `{"CI_NAME": "codeship"}`
	includes     // `{"env": "NODE", "includes": "/app"}`
	one_of       // `{"env": "EVENT", "any": ["A", "B"]}`: the variable is one of the values
	defined_not_ // `{"env": "PULL_REQUEST", "ne": "false"}`: the variable is there with another value
}

// UnetcCiCheck is a condition on the environment.
struct UnetcCiCheck {
	kind  UnetcCiKind
	name  string
	items []string
}

fn (check &UnetcCiCheck) holds() bool {
	return match check.kind {
		.set { os.getenv(check.name) != '' }
		.any { check.items.any(os.getenv(it) != '') }
		.equals { (os.getenv_opt(check.name) or { return false }) == check.items[0] }
		.includes { os.getenv(check.name).contains(check.items[0]) }
		.one_of { (os.getenv_opt(check.name) or { return false }) in check.items }
		.defined_not_ { (os.getenv_opt(check.name) or { return false }) != check.items[0] }
	}
}

fn unetc_ci_check(kind UnetcCiKind, name string, items []string) UnetcCiCheck {
	return UnetcCiCheck{
		kind:  kind
		name:  name
		items: items
	}
}

// UnetcCiVendor is a vendor of vendors.json: every condition of `env` holds in its builds, and `pr` in
// those of a pull request (none: not known).
struct UnetcCiVendor {
	env []UnetcCiCheck
	pr  []UnetcCiCheck
}

// unetc_ci is a vendor with `"env": env` and, when it is not '', `"pr": pr`, both the name of a variable.
fn unetc_ci(env string, pr string) UnetcCiVendor {
	return UnetcCiVendor{
		env: [unetc_ci_check(.set, env, []string{})]
		pr:  if pr == '' { []UnetcCiCheck{} } else { [unetc_ci_check(.set, pr, []string{})] }
	}
}

// unetc_ci_pr is a vendor with `"env": env` and a condition on the pull request.
fn unetc_ci_pr(env string, kind UnetcCiKind, name string, items []string) UnetcCiVendor {
	return UnetcCiVendor{
		env: [unetc_ci_check(.set, env, []string{})]
		pr:  [unetc_ci_check(kind, name, items)]
	}
}

// unetc_ci_vendors is vendors.json of ci-info 4.5.0, in its order.
fn unetc_ci_vendors() []UnetcCiVendor {
	return [
		unetc_ci('AGOLA_GIT_REF', 'AGOLA_PULL_REQUEST_ID'),
		unetc_ci('ALPIC_HOST', ''),
		unetc_ci_pr('AC_APPCIRCLE', .defined_not_, 'AC_GIT_PR', ['false']),
		unetc_ci('APPVEYOR', 'APPVEYOR_PULL_REQUEST_NUMBER'),
		unetc_ci_pr('CODEBUILD_BUILD_ARN', .one_of, 'CODEBUILD_WEBHOOK_EVENT', [
			'PULL_REQUEST_CREATED',
			'PULL_REQUEST_UPDATED',
			'PULL_REQUEST_REOPENED',
		]),
		unetc_ci_pr('TF_BUILD', .equals, 'BUILD_REASON', ['PullRequest']),
		unetc_ci('bamboo_planKey', ''),
		unetc_ci('BITBUCKET_COMMIT', 'BITBUCKET_PR_ID'),
		unetc_ci('BITRISE_IO', 'BITRISE_PULL_REQUEST'),
		unetc_ci('BUDDY_WORKSPACE_ID', 'BUDDY_EXECUTION_PULL_REQUEST_ID'),
		unetc_ci_pr('BUILDKITE', .defined_not_, 'BUILDKITE_PULL_REQUEST', ['false']),
		unetc_ci('CAPAWESOME_CLOUD', ''),
		unetc_ci('CIRCLECI', 'CIRCLE_PULL_REQUEST'),
		unetc_ci('CIRRUS_CI', 'CIRRUS_PR'),
		unetc_ci('CF_PAGES', ''),
		unetc_ci('WORKERS_CI', ''),
		unetc_ci_pr('CF_BUILD_ID', .any, '', ['CF_PULL_REQUEST_NUMBER', 'CF_PULL_REQUEST_ID']),
		unetc_ci('CM_BUILD_ID', 'CM_PULL_REQUEST'),
		UnetcCiVendor{
			env: [unetc_ci_check(.equals, 'CI_NAME', ['codeship'])]
		},
		unetc_ci_pr('DRONE', .equals, 'DRONE_BUILD_EVENT', ['pull_request']),
		unetc_ci('DSARI', ''),
		unetc_ci('EARTHLY_CI', ''),
		unetc_ci('EAS_BUILD', ''),
		unetc_ci('GERRIT_PROJECT', ''),
		unetc_ci('GITEA_ACTIONS', ''),
		unetc_ci_pr('GITHUB_ACTIONS', .equals, 'GITHUB_EVENT_NAME', ['pull_request']),
		unetc_ci('GITLAB_CI', 'CI_MERGE_REQUEST_ID'),
		unetc_ci('GO_PIPELINE_LABEL', ''),
		unetc_ci('BUILDER_OUTPUT', ''),
		unetc_ci('HARNESS_BUILD_ID', ''),
		UnetcCiVendor{
			env: [unetc_ci_check(.includes, 'NODE', ['/app/.heroku/node/bin/node'])]
		},
		unetc_ci('HUDSON_URL', ''),
		UnetcCiVendor{
			env: [unetc_ci_check(.set, 'JENKINS_URL', []string{}),
				unetc_ci_check(.set, 'BUILD_ID', []string{})]
			pr:  [unetc_ci_check(.any, '', ['ghprbPullId', 'CHANGE_ID'])]
		},
		unetc_ci('LAYERCI', 'LAYERCI_PULL_REQUEST'),
		unetc_ci('MAGNUM', ''),
		unetc_ci_pr('NETLIFY', .defined_not_, 'PULL_REQUEST', ['false']),
		unetc_ci_pr('NEVERCODE', .defined_not_, 'NEVERCODE_PULL_REQUEST', ['false']),
		unetc_ci('PROW_JOB_ID', ''),
		unetc_ci('RELEASE_BUILD_ID', ''),
		unetc_ci_pr('RENDER', .equals, 'IS_PULL_REQUEST', ['true']),
		unetc_ci('RWX', ''),
		unetc_ci('SAILCI', 'SAIL_PULL_REQUEST_NUMBER'),
		unetc_ci_pr('SCREWDRIVER', .defined_not_, 'SD_PULL_REQUEST', ['false']),
		unetc_ci('SEMAPHORE', 'PULL_REQUEST_NUMBER'),
		UnetcCiVendor{
			env: [unetc_ci_check(.equals, 'CI_NAME', ['sourcehut'])]
		},
		unetc_ci('STRIDER', ''),
		UnetcCiVendor{
			env: [unetc_ci_check(.set, 'TASK_ID', []string{}),
				unetc_ci_check(.set, 'RUN_ID', []string{})]
		},
		unetc_ci('TEAMCITY_VERSION', ''),
		unetc_ci_pr('TRAVIS', .defined_not_, 'TRAVIS_PULL_REQUEST', ['false']),
		unetc_ci_pr('VELA', .equals, 'VELA_PULL_REQUEST', ['1']),
		UnetcCiVendor{
			env: [unetc_ci_check(.any, '', ['NOW_BUILDER', 'VERCEL'])]
			pr:  [unetc_ci_check(.set, 'VERCEL_GIT_PULL_REQUEST_ID', []string{})]
		},
		unetc_ci('APPCENTER_BUILD_ID', ''),
		UnetcCiVendor{
			env: [unetc_ci_check(.equals, 'CI', ['woodpecker'])]
			pr:  [unetc_ci_check(.equals, 'CI_BUILD_EVENT', ['pull_request'])]
		},
		unetc_ci('CI_XCODE_PROJECT', 'CI_PULL_REQUEST_NUMBER'),
		unetc_ci('XCS', ''),
	]
}

// unetc_is_pull_request is `ci.isPR`: what the last vendor whose conditions hold says.
fn unetc_is_pull_request() bool {
	if os.getenv('CI') == 'false' {
		return false
	}
	mut is_pr := false
	for vendor in unetc_ci_vendors() {
		if vendor.env.all(it.holds()) {
			is_pr = vendor.pr.len > 0 && vendor.pr[0].holds()
		}
	}
	return is_pr
}

// ---- options

struct UnetcOptions {
	terms                        []string
	check_dates                  bool
	check_dates_on_pull_requests bool
	allow_warning_comments       bool
	date                         string // '' is today's
	values                       OptionObject
}

fn unetc_options(options []json2.Any) !UnetcOptions {
	o := option_object(unicorn_expiring_todo_comments, options, ['terms', 'ignore', 'checkDates',
		'checkDatesOnPullRequests', 'allowWarningComments', 'date'])!
	mut date := ''
	if value := o.values['date'] {
		if value !is string {
			return error('option `date` of `${unicorn_expiring_todo_comments}` must be a text')
		}
		date = value as string
		if date.len != 10 || date[4] != `-` || date[7] != `-`
			|| !(date[..4] + date[5..7] + date[8..]).bytes().all(it.is_digit()) {
			return error('option `date` of `${unicorn_expiring_todo_comments}` must be a date (YYYY-MM-DD)')
		}
	}
	return UnetcOptions{
		terms:                        o.string_list('terms')!
		check_dates:                  o.bool_value('checkDates')!
		check_dates_on_pull_requests: o.bool_value('checkDatesOnPullRequests')!
		allow_warning_comments:       o.bool_value('allowWarningComments')!
		date:                         date
		values:                       o
	}
}

// UnetcTerm is a term and its regular expression, without flags (they are `iu`).
struct UnetcTerm {
	text   string
	source string
	needle string // in lower case; '' when it is not ASCII
}

// unetc_term ports the map of `termPatterns`, which are the patterns of no-warning-comments too (its
// `location` is undefined here: anywhere).
fn unetc_term(term string) UnetcTerm {
	mut source := ''
	for r in term.runes() {
		if r in [`$`, `(`, `)`, `*`, `+`, `.`, `?`, `[`, `\\`, `]`, `^`, `{`, `|`, `}`] {
			source += '\\'
		}
		source += r.str()
	}
	if term.len > 0 && uncomments_is_word(term[0]) {
		source = '\\b' + source
	}
	if term.len > 0 && uncomments_is_word(term[term.len - 1]) {
		source += '\\b'
	}
	return UnetcTerm{
		text:   term
		source: source
		needle: if term.is_ascii() { term.to_lower_ascii() } else { '' }
	}
}

// unetc_matching_terms are the terms whose pattern matches a text.
fn (mut c Checker) unetc_matching_terms(terms []UnetcTerm, text string) ![]string {
	mut out := []string{}
	lower := text.to_lower_ascii()
	odd := uncomments_has_odd_case(text)
	for term in terms {
		if term.needle != '' && !odd && !lower.contains(term.needle) {
			continue
		}
		if c.uncomments_test(term.source, 'iu', text)! {
			out << term.text
		}
	}
	return out
}

// ---- the arguments of a TODO

enum UnetcKind {
	dates
	dependencies
	peer_dependencies
	engines
	package_versions
	unknowns
}

// UnetcArgument is an argument of a TODO: `[2030-01-01, +name, name@>1, >1, peer:name@>1, engine:node@>8]`.
struct UnetcArgument {
	kind      UnetcKind
	text      string // dates and unknowns
	name      string
	condition string
	version   string
}

fn (mut c Checker) unetc_match(source string, flags string, text string) !([]string, bool) {
	regex := c.cached_js_regex(source, flags)!
	groups := vsem_match(&regex, text) or { return []string{}, false }
	return groups, true
}

// unetc_argument ports parseArgument.
fn (mut c Checker) unetc_argument(text string, has_package bool) !UnetcArgument {
	_, is_date := c.unetc_match(r'^\d{4}-\d{2}-\d{2}$', '', text)!
	if is_date {
		return UnetcArgument{
			kind: .dates
			text: text
		}
	}
	if has_package {
		_, is_inclusion := c.unetc_match(r'^[+\-]\s*\S{2,}', '', text)!
		if is_inclusion {
			return UnetcArgument{
				kind:      .dependencies
				name:      js_trim(text[1..])
				condition: if text[0] == `+` { 'in' } else { 'out' }
			}
		}
		comparison, is_comparison := c.unetc_match(r'^(\S{2,})@(>|>=)(' + unetc_version_source + r')$',
			'i', text)!
		if is_comparison {
			name, condition, version := comparison[1], comparison[2], comparison[3]
			if name == 'engine:node' {
				return UnetcArgument{
					kind:      .engines
					condition: condition
					version:   version
				}
			}
			if name.starts_with('peer:') {
				return UnetcArgument{
					kind:      .peer_dependencies
					name:      name['peer:'.len..]
					condition: condition
					version:   version
				}
			}
			if !name.starts_with('engine:') {
				return UnetcArgument{
					kind:      .dependencies
					name:      name
					condition: condition
					version:   version
				}
			}
		}
		own, is_own := c.unetc_match('^(>|>=)(' + unetc_version_source + r')\s*$', '', text)!
		if is_own {
			return UnetcArgument{
				kind:      .package_versions
				condition: own[1]
				version:   own[2]
			}
		}
	}
	return UnetcArgument{
		kind: .unknowns
		text: text
	}
}

// unetc_arguments ports parseTodoWithArguments: the arguments between the first brackets.
fn (mut c Checker) unetc_arguments(text string, has_package bool) !([]UnetcArgument, bool) {
	open := text.index('[') or { return []UnetcArgument{}, false }
	close := text.index_after(']', open + 1) or { return []UnetcArgument{}, false }
	mut out := []UnetcArgument{}
	for argument in text[open + 1..close].split(',') {
		out << c.unetc_argument(js_trim(argument), has_package)!
	}
	return out, true
}

// unetc_todo_message ports parseTodoMessage.
fn unetc_todo_message(text string) string {
	after := js_trim(text[(text.index(']') or { -1 }) + 1..])
	return if after.starts_with(':') { js_trim(after[1..]) } else { after }
}

// ---- dates and versions

// unetc_date_days is Date.parse of a `YYYY-MM-DD` in days: none for a month or a day that cannot be,
// and a day past the end of the month is one of the next, as V8 has it.
fn unetc_date_days(text string) ?int {
	year := text[..4].int()
	month := text[5..7].int()
	day := text[8..10].int()
	if month < 1 || month > 12 || day < 1 || day > 31 {
		return none
	}
	// The days before the first of the month, with the year starting in March.
	y := if month <= 2 { year - 1 + 400 } else { year + 400 }
	m := if month <= 2 { month + 9 } else { month - 3 }
	return 365 * y + y / 4 - y / 100 + y / 400 + (153 * m + 2) / 5 + day
}

fn unetc_reached_date(past string, now string) bool {
	return (unetc_date_days(past) or { return false }) < (unetc_date_days(now) or { return false })
}

// unetc_is_truthy: the value of a package.json is truthy.
fn unetc_is_truthy(value json2.Any) bool {
	return match value {
		string { value != '' }
		bool { value }
		json2.Null { false }
		[]json2.Any, map[string]json2.Any { true }
		else { value.f64() != 0 }
	}
}

// unetc_coerce ports tryToCoerceVersion.
fn (mut c Checker) unetc_coerce(raw json2.Any, semver &VsemRe) !(VsemVersion, bool) {
	if !unetc_is_truthy(raw) {
		return VsemVersion{}, false
	}
	mut version := js_string_of_json(raw)
	for noise in ['>=', '<=', '>', '<', '~', '^'] {
		if version.starts_with(noise) {
			version = version[noise.len..]
			break
		}
	}
	version = version.all_before(' ')
	if parsed := semver.version(version) {
		return parsed, true
	}
	groups, found := c.unetc_match(r'(^|[^\d])(\d{1,16})(?:\.(\d{1,16}))?(?:\.(\d{1,16}))?(?:$|[^\d])',
		'', version)!
	if !found {
		return VsemVersion{}, false
	}
	minor := if groups[3] == '' { '0' } else { groups[3] }
	patch := if groups[4] == '' { '0' } else { groups[4] }
	coerced := semver.version('${groups[2]}.${minor}.${patch}') or { return VsemVersion{}, false }
	return coerced, true
}

// unetc_satisfies ports satisfiesRange: `semver.satisfies(version, condition + range,
// {includePrerelease: true})` for a range that is one version, which can lack its last numbers (`>1`
// is `>=2.0.0-0` and `>=1.2` is `>=1.2.0-0`).
fn unetc_satisfies(version VsemVersion, condition string, range string, semver &VsemRe) bool {
	wanted := range.all_before('+')
	parts := wanted.split('.')
	if parts.len > 2 || wanted.contains('-') {
		full := semver.version(wanted) or { return false }
		order := vsem_compare(version, full)
		return if condition == '>' { order > 0 } else { order >= 0 }
	}
	if parts.any(it.len > 1 && it[0] == `0`) {
		return false
	}
	mut numbers := parts.clone()
	if condition == '>' {
		numbers[numbers.len - 1] = vsem_inc(numbers[numbers.len - 1])
	}
	if numbers.len == 1 {
		numbers << '0'
	}
	lowest := semver.version('${numbers[0]}.${numbers[1]}.0-0') or { return false }
	return vsem_compare(version, lowest) >= 0
}

// unetc_with_text is a version whose text is that of its numbers.
fn unetc_with_text(version VsemVersion, patch i64, prerelease []VsemId) VsemVersion {
	mut text := '${version.major}.${version.minor}.${patch}'
	if prerelease.len > 0 {
		text += '-' + prerelease.map(it.text).join('.')
	}
	return VsemVersion{
		major:      version.major
		minor:      version.minor
		patch:      patch
		prerelease: prerelease
		version:    text
	}
}

// unetc_range_floor ports getRangeFloor: `semver.minVersion(range)` of a valid range.
fn unetc_range_floor(raw json2.Any, semver &VsemRe) (VsemVersion, bool) {
	if raw !is string {
		return VsemVersion{}, false
	}
	range := semver.range(raw as string) or { return VsemVersion{}, false }
	for text in ['0.0.0', '0.0.0-0'] {
		lowest := semver.version(text) or { return VsemVersion{}, false }
		if range.test(lowest) {
			return lowest, true
		}
	}
	mut lowest := VsemVersion{}
	mut found := false
	for simple in range.set {
		mut set_lowest := VsemVersion{}
		mut set_found := false
		for comparator in simple.comps {
			if comparator.any || comparator.operator in ['<', '<='] {
				continue
			}
			mut version := comparator.semver
			if comparator.operator == '>' {
				version = if version.prerelease.len == 0 {
					unetc_with_text(version, version.patch + 1, [])
				} else {
					mut prerelease := version.prerelease.clone()
					prerelease << VsemId{
						is_num: true
						text:   '0'
					}
					unetc_with_text(version, version.patch, prerelease)
				}
			}
			if !set_found || vsem_compare(version, set_lowest) > 0 {
				set_lowest = version
				set_found = true
			}
		}
		if set_found && (!found || vsem_compare(lowest, set_lowest) > 0) {
			lowest = set_lowest
			found = true
		}
	}
	if found && range.test(lowest) {
		return lowest, true
	}
	return VsemVersion{}, false
}

// ---- the package.json

// UnetcPackage are the parts of the closest package.json the rule reads.
struct UnetcPackage {
	found        bool
	version      json2.Any = json2.Any(json2.Null{})
	dependencies map[string]json2.Any
	peers        map[string]json2.Any
	engines      map[string]json2.Any
	semver       VsemRe
}

fn unetc_package(directory string) !UnetcPackage {
	file := unc_read_package_json(directory) or {
		return UnetcPackage{
			semver: vsem_re()!
		}
	}
	object := fn [file] (key string) map[string]json2.Any {
		value := file.fields[key] or { return map[string]json2.Any{} }
		if value is map[string]json2.Any {
			return value.as_map()
		}
		return map[string]json2.Any{}
	}
	mut dependencies := object('dependencies').clone()
	for name, version in object('devDependencies') {
		dependencies[name] = version
	}
	return UnetcPackage{
		found:        true
		version:      file.fields['version'] or { json2.Any(json2.Null{}) }
		dependencies: dependencies
		peers:        object('peerDependencies')
		engines:      object('engines')
		semver:       vsem_re()!
	}
}

// ---- the rule

// UnetcRun is what the rule keeps for a file.
struct UnetcRun {
	terms      []UnetcTerm
	ignore     []UncRegexp
	directory  string
	today      string
	check_date bool
mut:
	package  UnetcPackage
	read     bool
	findings []Finding
}

fn (mut run UnetcRun) report(c &Checker, comment SourceToken, message string, message_id string, data map[string]string) {
	mut all := data.clone()
	all['message'] = message
	run.findings << c.uncomments_finding(comment, message_id, all)
}

// unetc_process ports processComment for a line of a comment: whether the line is left for
// no-warning-comments.
fn (mut c Checker) unetc_process(mut run UnetcRun, comment SourceToken, value string) !bool {
	if unc_matches_any_regexp(value, run.ignore) {
		return false
	}
	if c.unetc_matching_terms(run.terms, value)!.len == 0 {
		return true
	}
	if !run.read {
		run.package = unetc_package(run.directory)!
		run.read = true
	}
	arguments, has_arguments := c.unetc_arguments(value, run.package.found)!
	if !has_arguments {
		return true
	}
	message := unetc_todo_message(value)
	mut used := false
	dates := arguments.filter(it.kind == .dates)
	if dates.len > 1 {
		used = true
		run.report(c, comment, message, 'unicorn/avoidMultipleDates', {
			'expirationDates': dates.map(it.text).join(', ')
		})
	} else if dates.len == 1 {
		used = true
		if run.check_date && unetc_reached_date(dates[0].text, run.today) {
			run.report(c, comment, message, 'unicorn/expiredTodo', {
				'expirationDate': dates[0].text
			})
		}
	}
	versions := arguments.filter(it.kind == .package_versions)
	if versions.len > 1 {
		used = true
		run.report(c, comment, message, 'unicorn/avoidMultiplePackageVersions', {
			'versions': versions.map(it.condition + it.version).join(', ')
		})
	} else if versions.len == 1 {
		used = true
		wanted := versions[0]
		version, known := c.unetc_coerce(run.package.version, &run.package.semver)!
		if known && unetc_satisfies(version, wanted.condition, wanted.version, &run.package.semver) {
			run.report(c, comment, message, 'unicorn/reachedPackageVersion', {
				'comparison': wanted.condition + wanted.version
			})
		}
	}
	for dependency in arguments {
		if dependency.kind != .dependencies {
			continue
		}
		used = true
		raw := run.package.dependencies[dependency.name] or { json2.Any(json2.Null{}) }
		has_target := unetc_is_truthy(raw) || (dependency.name !in run.package.dependencies
			&& dependency.name in unetc_object_properties)
		if dependency.condition in ['in', 'out'] {
			if (dependency.condition == 'in') == has_target {
				run.report(c, comment, message, if has_target {
					'unicorn/havePackage'
				} else {
					'unicorn/dontHavePackage'
				}, {
					'package': dependency.name
				})
			}
			continue
		}
		if raw is string && raw.starts_with('catalog:') {
			run.report(c, comment, message, 'unicorn/unsupportedCatalogProtocol', {
				'dependencyType': 'dependency'
				'package':        dependency.name
			})
			continue
		}
		version, known := c.unetc_coerce(raw, &run.package.semver)!
		if known
			&& unetc_satisfies(version, dependency.condition, dependency.version, &run.package.semver) {
			run.report(c, comment, message, 'unicorn/versionMatches', {
				'comparison': '${dependency.name} ${dependency.condition} ${dependency.version}'
			})
		}
	}
	for peer in arguments {
		if peer.kind != .peer_dependencies {
			continue
		}
		used = true
		raw := run.package.peers[peer.name] or { continue }
		if !unetc_is_truthy(raw) {
			continue
		}
		if raw is string && raw.starts_with('catalog:') {
			run.report(c, comment, message, 'unicorn/unsupportedCatalogProtocol', {
				'dependencyType': 'peer dependency'
				'package':        peer.name
			})
			continue
		}
		version, known := unetc_range_floor(raw, &run.package.semver)
		if known && unetc_satisfies(version, peer.condition, peer.version, &run.package.semver) {
			run.report(c, comment, message, 'unicorn/peerVersionMatches', {
				'comparison': '${peer.name} ${peer.condition} ${peer.version}'
			})
		}
	}
	for engine in arguments {
		if engine.kind != .engines {
			continue
		}
		used = true
		raw := run.package.engines['node'] or { continue }
		version, known := c.unetc_coerce(raw, &run.package.semver)!
		if known && unetc_satisfies(version, engine.condition, engine.version, &run.package.semver) {
			run.report(c, comment, message, 'unicorn/engineMatches', {
				'comparison': 'node${engine.condition}${engine.version}'
			})
		}
	}
	for argument in arguments {
		if argument.kind != .unknowns {
			continue
		}
		unknown := argument.text
		// In this case, check if there's just an '@' missing before a '>' or '>='.
		comparison := unknown.index('>') or { -1 }
		if comparison >= 0 && !unknown.contains('@') {
			fixed := unknown[..comparison] + '@' + unknown[comparison..]
			if c.unetc_argument(fixed, run.package.found)!.kind != .unknowns {
				used = true
				run.report(c, comment, message, 'unicorn/missingAtSymbol', {
					'original': unknown
					'fix':      fixed
				})
				continue
			}
		}
		without_spaces := unknown.replace(' ', '')
		if c.unetc_argument(without_spaces, run.package.found)!.kind == .unknowns {
			continue
		}
		used = true
		run.report(c, comment, message, 'unicorn/removeWhitespaces', {
			'original': unknown
			'fix':      without_spaces
		})
	}
	return !used
}

// unetc_unexpected ports checkComment of ESLint's no-warning-comments for a line that is left.
fn (mut c Checker) unetc_unexpected(terms []UnetcTerm, comment SourceToken, value string) ![]Finding {
	mut findings := []Finding{}
	trimmed := js_trim(value)
	is_block := comment.kind == .block_comment
	if (!is_block && trimmed.starts_with('eslint-')) || (is_block && nwc_is_directive(trimmed)) {
		if nwc_names_self(value) {
			return findings
		}
	}
	matched := c.unetc_matching_terms(terms, value)!
	if matched.len == 0 {
		return findings
	}
	mut display := ''
	mut truncated := false
	for word in nwc_split_space(trimmed) {
		candidate := if display == '' { word } else { '${display} ${word}' }
		if utf16_units(candidate).len > nwc_char_limit {
			truncated = true
			break
		}
		display = candidate
	}
	for term in matched {
		findings << c.uncomments_finding(comment, 'unexpectedComment', {
			'matchedTerm': term
			'comment':     display + if truncated { '...' } else { '' }
		})
	}
	return findings
}

// uncss_todo_run is what the rule starts a file with.
fn (mut c Checker) uncss_todo_run(options UnetcOptions, abs_path string) !UnetcRun {
	return UnetcRun{
		terms:      options.terms.map(unetc_term(it))
		ignore:     c.unc_option_regexps(options.values, 'ignore')!
		directory:  os.dir(abs_path)
		today:      if options.date == '' { time.utc().ymmdd() } else { options.date }
		check_date: options.check_dates && (options.check_dates_on_pull_requests
			|| !unetc_is_pull_request())
	}
}

// uncss_expiring_todo_comments is the rule on a .css file: it reports while it is created, and
// no-warning-comments on the root.
fn (mut f CssFile) uncss_expiring_todo_comments() ! {
	mut c := f.checker
	options := unetc_options(f.options)!
	mut run := c.uncss_todo_run(options, f.path)!
	mut unexpected := []Finding{}
	for comment in f.uncss_comments() {
		value := c.unb_comment_value(comment)
		if c.unetc_matching_terms(run.terms, value)!.len == 0 || f.uncss_is_directive(comment) {
			continue
		}
		for line in value.split('\n') {
			if c.unetc_process(mut run, comment, line)! && !options.allow_warning_comments {
				unexpected << c.unetc_unexpected(run.terms, comment, line)!
			}
		}
	}
	f.uncss_created()
	for finding in run.findings {
		f.uncss_add_comment(finding)
	}
	f.uncss_on_root()
	for finding in unexpected {
		f.uncss_add_comment(finding)
	}
}

fn (mut c Checker) lint_unicorn_expiring_todo_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := unetc_options(c.rule_options(unicorn_expiring_todo_comments))!
	mut run := c.uncss_todo_run(options, abs_path)!
	mut unexpected := []Finding{}
	for comment in c.file_comments(root) {
		stats.checked++
		if comment.kind == .shebang_comment {
			continue
		}
		value := c.unb_comment_value(comment)
		// A comment without a term is only needed for no-warning-comments, which reports none either.
		if c.unetc_matching_terms(run.terms, value)!.len == 0
			|| c.unb_is_disable_or_enable_directive(comment) {
			continue
		}
		for line in value.split('\n') {
			if c.unetc_process(mut run, comment, line)! && !options.allow_warning_comments {
				unexpected << c.unetc_unexpected(run.terms, comment, line)!
			}
		}
	}
	// The rule reports while it is created, and no-warning-comments at the end.
	run.findings << unexpected
	stats.eval_ms += ms(sw.elapsed())
	return run.findings
}

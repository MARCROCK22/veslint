// Generates rules/jsx_a11y_tables.v: what the rules of eslint-plugin-jsx-a11y 6.10.2 read from
// aria-query, axobject-query, emoji-regex and language-tags, from build/upstream/react-plugins.
// Dev-time only: `node tools/gen_jsx_a11y_tables.mjs` (with V=<path to v> if `v` is not in PATH; it
// formats the output with v fmt).
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const plugins = path.join(root, 'build/upstream/react-plugins/node_modules');
// The packages as the plugin resolves them.
const require = createRequire(path.join(fs.realpathSync(plugins), 'eslint-plugin-jsx-a11y/lib/index.js'));
const { aria, dom, roles, elementRoles, roleElements } = require('aria-query');
const { AXObjects, AXObjectRoles, elementAXObjects } = require('axobject-query');
const emojiRegex = require('emoji-regex');
const registryOf = createRequire(require.resolve('language-tags'));
const index = registryOf('language-subtag-registry/data/json/index.json');
const registry = registryOf('language-subtag-registry/data/json/registry.json');
// package.json of a package its dependent resolves: some do not export it.
const version = (name, from = require) => {
  let dir = path.dirname(from.resolve(name));
  for (;;) {
    const file = path.join(dir, 'package.json');
    const json = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : {};
    if (json.name === name) return json.version;
    if (path.dirname(dir) === dir) throw new Error(`no package.json of ${name}`);
    dir = path.dirname(dir);
  }
};
const registryVersion = JSON.parse(fs.readFileSync(path.join(path.dirname(registryOf.resolve('language-subtag-registry/data/json/index.json')), '../../package.json'), 'utf8')).version;

const check = (condition, message) => { if (!condition) throw new Error(message); };
const str = s => {
  check(typeof s === 'string' && !/['\\$\n]/.test(s), `a text the table cannot have: ${s}`);
  return `'${s}'`;
};
const list = (items, empty = '[]string{}') => items.length ? `[${items.join(', ')}]` : empty;

// aria: the bits of `supports` are the indices of these names.
const ariaNames = aria.keys();
check(ariaNames.length <= 64, 'more aria attributes than bits');
const ariaLines = ariaNames.map(name => {
  const { type, values = [], allowUndefined = false } = aria.get(name);
  check(new Set(values.map(String)).size === values.length, `${name} has a value as a boolean and as a text`);
  const fields = [`name: ${str(name)}`, `typ: ${str(type)}`];
  if (values.length) fields.push(`values: ${list(values.map(v => str(String(v))))}`);
  const booleans = values.filter(v => typeof v === 'boolean');
  if (booleans.length) fields.push(`booleans: ${list(booleans.map(String))}`);
  if (allowUndefined) fields.push('allow_undefined: true');
  return `\tJxtAria{${fields.join(', ')}},`;
});

const isWidget = role => role.superClass.some(classes => classes.includes('widget'));
const roleLines = roles.keys().map(name => {
  const role = roles.get(name);
  const required = Object.keys(role.requiredProps);
  const supports = ariaNames.reduce((bits, attribute, i) => attribute in role.props ? bits | (1n << BigInt(i)) : bits, 0n);
  const fields = [];
  if (role.abstract) fields.push('abstract: true');
  if (isWidget(role)) fields.push('widget: true');
  if (required.length) fields.push(`required: ${list(required.map(str))}`);
  fields.push(`supports: u64(0x${supports.toString(16)})`);
  return `\t${str(name)}: JxtRole{${fields.join(', ')}}`;
});

// The schemas of isInteractiveElement and isNonInteractiveElement: these two do not take the role
// `generic` the same way.
const nonInteractive = generic => new Set(roles.keys()
  .filter(name => !roles.get(name).abstract && name !== 'toolbar' && (generic || name !== 'generic') && !isWidget(roles.get(name)))
  .concat('progressbar'));
const interactive = new Set(roles.keys()
  .filter(name => !roles.get(name).abstract && name !== 'progressbar' && isWidget(roles.get(name)))
  .concat('toolbar'));
check(!isWidget(roles.get('generic')), 'the role generic is a widget');
const rolesSchemas = test => [...elementRoles].filter(([, names]) => test(names)).map(([schema]) => schema);
const axSchemas = types => [...elementAXObjects]
  .filter(([, names]) => names.every(name => types.includes(AXObjects.get(name).type))).map(([schema]) => schema);
const schemaAttribute = ({ name, value }) => `JxtAttribute{name: ${str(name)}${value ? `, value: ${str(value)}` : ''}}`;
// A map of the elements: the attributes of each one of the schemas with that name.
const schemaMap = (name, comment, schemas) => {
  const byElement = new Map();
  for (const schema of schemas) {
    if (!byElement.has(schema.name)) byElement.set(schema.name, []);
    byElement.get(schema.name).push(schema.attributes ?? []);
  }
  return [
    ...comment.map(line => `// ${line}`),
    `const ${name} = {`,
    ...[...byElement].map(([element, all]) => `\t${str(element)}: [${all.map(attributes => list(attributes.map(schemaAttribute), '[]JxtAttribute{}')).join(', ')}]`),
    '}',
    '',
  ];
};

// The elements isSemanticRoleElement looks for, with the roles of their AXObjects.
const semanticLines = [...elementAXObjects].map(([concept, names]) => {
  const of = [...new Set(names.flatMap(name => [...AXObjectRoles.get(name) ?? []].map(role => role.name)))];
  const attributes = concept.attributes ?? [];
  check(attributes.every(a => a.value !== ''), `${concept.name} has an empty value`);
  const fields = [`element: ${str(concept.name)}`];
  if (attributes.length) fields.push(`attributes: ${list(attributes.map(schemaAttribute))}`);
  if (of.length) fields.push(`roles: ${list(of.map(str))}`);
  return [of.length, `\tJxtSemantic{${fields.join(', ')}},`];
}).filter(([n]) => n).map(([, line]) => line);

// formatTag of prefer-tag-over-role.
const formatTag = tag => {
  if (!tag.attributes) return `<${tag.name}>`;
  const [attribute] = tag.attributes;
  return `<${tag.name} ${attribute.name}=${attribute.value ? `"${attribute.value}"` : '...'}>`;
};
const tagLines = [...roleElements].map(([role, set]) => {
  const tags = [...set].map(formatTag);
  const text = tags.length === 1 ? tags[0] : [tags.slice(0, -1).join(', '), tags.at(-1)].join(', or ');
  return `\t${str(role)}: JxtTags{elements: ${list([...new Set([...set].map(tag => tag.name))].map(str))}, text: ${str(text)}}`;
});

// language-tags looks a code up in the index: the number of its record for each of its types.
const codes = { language: [], extlang: [], script: [], region: [], variant: [] };
const deprecated = { language: [], extlang: [], script: [], region: [], variant: [] };
const tags = [], deprecatedTags = [], suppressed = [];
for (const [code, types] of Object.entries(index)) {
  check(!/[\s:]/.test(code), `a code with a space: ${code}`);
  if (types.grandfathered || types.redundant) {
    (registry[types.grandfathered || types.redundant].Deprecated ? deprecatedTags : tags).push(code);
  }
  for (const type of Object.keys(codes)) {
    if (types[type] === undefined) continue;
    const record = registry[types[type]];
    codes[type].push(code);
    if (record.Deprecated) deprecated[type].push(code);
    if (type === 'language' && record['Suppress-Script']) suppressed.push(`${code}:${record['Suppress-Script'].toLowerCase()}`);
    check(types[type] !== 0 || code === 'aa', `the first record is ${code}`);
  }
}
check(index.aa.language === 0, 'the first record is not the language aa');
const words = (name, comment, items) => {
  const lines = [''];
  for (const item of items) {
    if (lines.at(-1).length + item.length > 110) lines.push('');
    lines[lines.length - 1] += `${item} `;
  }
  return [...comment.map(line => `// ${line}`), `const ${name} = ' ' +`, ...lines.map((line, i) => `\t${str(line)}${i + 1 < lines.length ? ' +' : ''}`), ''];
};

const emoji = emojiRegex();
check(emoji.flags === 'g', `the flags of emoji-regex: ${emoji.flags}`);
for (let i = 0; i < 128; i++) check(!emojiRegex().test(String.fromCharCode(i)), 'emoji-regex matches ASCII');
const emojiSource = emoji.source.replace(/[^\x20-\x7e]/g, c => `\\u${c.charCodeAt(0).toString(16).padStart(4, '0')}`);
check(!emojiSource.includes("'"), 'a quote in the pattern');

const out = [
  'module rules',
  '',
  `// Generated by tools/gen_jsx_a11y_tables.mjs from aria-query ${version('aria-query')}, axobject-query ${version('axobject-query')},`,
  `// emoji-regex ${version('emoji-regex')} and language-tags ${version('language-tags')} (language-subtag-registry ${registryVersion}): do not edit.`,
  '',
  'struct JxtAria {',
  '\tname string',
  '\ttyp string',
  '\t// values are the ones a token can have, as texts; those that are booleans are in `booleans` too.',
  '\tvalues []string',
  '\tbooleans []bool',
  '\tallow_undefined bool',
  '}',
  '',
  'struct JxtRole {',
  '\tabstract bool',
  '\twidget bool // one of its ancestors is the role `widget`',
  '\trequired []string',
  '\tsupports u64 // a bit for each one of jxt_aria, in its order',
  '}',
  '',
  'struct JxtAttribute {',
  '\tname string',
  "\tvalue string // '' for any",
  '}',
  '',
  'struct JxtSemantic {',
  '\telement string',
  '\tattributes []JxtAttribute',
  '\troles []string',
  '}',
  '',
  'struct JxtTags {',
  '\telements []string',
  '\ttext string',
  '}',
  '',
  "// jxt_aria is aria-query's `aria`, in its order.",
  'const jxt_aria = [',
  ...ariaLines,
  ']',
  '',
  "// jxt_roles is aria-query's `roles`.",
  'const jxt_roles = {',
  ...roleLines,
  '}',
  '',
  "// jxt_dom is aria-query's `dom`: the elements of HTML, true for the reserved ones.",
  'const jxt_dom = {',
  ...dom.keys().map(name => `\t${str(name)}: ${Boolean(dom.get(name).reserved)}`),
  '}',
  '',
  ...schemaMap('jxt_interactive_elements', ['jxt_interactive_elements are interactiveElementRoleSchemas: elements with an interactive role.'],
    rolesSchemas(names => names.some(role => interactive.has(role)))),
  ...schemaMap('jxt_non_interactive_elements', ['jxt_non_interactive_elements are nonInteractiveElementRoleSchemas of isInteractiveElement.'],
    rolesSchemas(names => names.every(role => nonInteractive(true).has(role)))),
  ...schemaMap('jxt_non_generic_elements', ['jxt_non_generic_elements are nonInteractiveElementRoleSchemas of isNonInteractiveElement, which', 'leaves the role `generic` out.'],
    rolesSchemas(names => names.every(role => nonInteractive(false).has(role)))),
  ...schemaMap('jxt_interactive_ax_elements', ['jxt_interactive_ax_elements are interactiveElementAXObjectSchemas.'], axSchemas(['widget'])),
  ...schemaMap('jxt_non_interactive_ax_elements', ['jxt_non_interactive_ax_elements are nonInteractiveElementAXObjectSchemas.'], axSchemas(['window', 'structure'])),
  "// jxt_semantic_elements are axobject-query's `elementAXObjects` with the roles of their objects.",
  'const jxt_semantic_elements = [',
  ...semanticLines,
  ']',
  '',
  "// jxt_role_elements is aria-query's `roleElements`, with the text prefer-tag-over-role gives them.",
  'const jxt_role_elements = {',
  ...tagLines,
  '}',
  '',
  "// jxt_emoji is emoji-regex's pattern (flag `g`). No ASCII text matches it.",
  `const jxt_emoji = r'${emojiSource}'`,
  '',
  '// The codes of the language registry, between spaces.',
  '',
  ...words('jxt_tags', ['jxt_tags are the grandfathered and redundant tags that are not deprecated.'], tags),
  ...words('jxt_deprecated_tags', ['jxt_deprecated_tags are the grandfathered and redundant tags that are.'], deprecatedTags),
  ...Object.entries(codes).flatMap(([type, all]) => [
    ...words(`jxt_${type}s`, [`jxt_${type}s are the subtags of type ${type}.`], all),
    ...(deprecated[type].length ? words(`jxt_deprecated_${type}s`, [`jxt_deprecated_${type}s are the deprecated ones.`], deprecated[type]) : []),
  ]),
  ...words('jxt_suppressed_scripts', ['jxt_suppressed_scripts are the languages with a script they do not need (`Suppress-Script`).'], suppressed),
];
const file = path.join(root, 'rules/jsx_a11y_tables.v');
fs.writeFileSync(file, out.join('\n'));
execFileSync(process.env.V ?? 'v', ['fmt', '-w', file], { stdio: 'inherit' });
console.log(`${ariaNames.length} aria attributes, ${roles.keys().length} roles, ${dom.keys().length} elements, ${Object.keys(index).length} codes`,
  Object.entries(deprecated).map(([k, v]) => `${k} ${v.length}`).join(', '));

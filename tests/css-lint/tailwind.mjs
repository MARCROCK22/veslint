// The stylesheets compare.mjs lints with the customSyntax of tailwind-csstree: what its two syntaxes read
// in a way of their own, right and wrong, in the places where it can be, and pieces of all of it cut and
// mixed with a fixed seed.
const applied = [
  'flex', 'flex mt-2', '!flex', 'flex!', '!flex mt-2', 'flex! mt-2', '!flex!', 'flex !', 'flex ! mt-2', 'flex!mt-2', 'flex!important', 'flex !important', 'flex ! important',
  '!important', 'important', '!  important', '! flex', '!', '!!flex', 'flex! !important', 'flex!/*c*/ mt-2', 'flex /*c*/ mt-2', '/*c*/flex', 'flex!IMPORTANT', 'flex !IMPORTANT',
  'hover:flex', 'dark:hover:flex', 'hover:!flex', '!hover:flex', 'hover:flex!', 'hover: flex', 'hover :flex', 'hover:', ':flex', '2xl:flex', '2xl:flex!', '2xl', '2xl flex', '*:flex', '**:flex', '* flex',
  '*', '***:flex', '[&>a]:flex', '[&>a] flex', '[&[a]]:flex', '[mask-type:luminance]', '[mask-type:luminance]:flex', '[a', 'group-hover:[&>a]:flex', 'hover:[&>a]:', 'data-[x=y]:flex',
  'grid-cols-[200px_auto]', 'grid-cols-[200px_auto]!', 'hover:grid-cols-[a[b]c]/50', 'w-[calc(1px+2px)]', "before:content-['x']", 'w-[1px', 'w-[1px] [x:y]', 'w-[1px]flex',
  'max-w-(--w)', 'max-w-(--w)!', '!max-w-(--w)', 'lg:max-w-(--w)', 'bg-(color:--c)/50', 'max-w-(--w', 'max-w-((a)(b))', 'max-w-(--w)flex', 'bg-(--c)/[0.5]', '(--w)', 'url(a)',
  'bg-red-500/50', 'bg-red-500/half', 'hover:bg-red-500/50', 'bg-red-500/', 'bg-red-500 / 50', 'bg-red-500/50!', 'bg-red-500/50/60', 'bg-red-500/50%', 'bg-red-500/.5', 'bg-red-500/[0.5]', '/50', 'w-1/2', 'w-1/2 h-1/2',
  'p-0.5', 'hover:p-0.5', 'p-0.5!', '!p-0.5', 'p-0.5 m-1.5', 'p-0 .5', 'p-0.5/50', 'p-0.5.5', '-m-0.5', 'p-1.5rem', 'p-0.5:flex', '-mt-2', '--x', '-', '1', '1.5', '50%', '#a', 'a,b', 'a;b', '"a"', '@a', 'a+b', 'a|b', 'a.b', 'a:b.c', 'a\\:b', '\\!a', 'Ⓐ-1', 'theme(a.b)', '',
];
const values = [
  'theme(spacing.4)', 'theme(spacing.12)', 'theme(spacing[2.5])', 'theme(spacing.2.5)', 'theme(spacing.0.5)', 'theme(spacing[2.5].x)', 'theme(spacing [2.5])', 'theme(spacing["a"])', 'theme(spacing[2.5)', 'theme(spacing.-1)', 'theme(spacing+4)', 'theme(spacing 4)', 'theme(spacing.)', 'theme(spacing.4px)', 'theme(spacing.4 )', 'theme( spacing.4 )', 'theme(spacing.a b)',
  'theme(colors.red.500)', 'theme(colors.red)', 'theme(colors.gray.900/75%)', 'theme(colors.red.500 / 50%)', 'theme(colors.red.500 / 50)', 'theme(colors.red.500 /)', 'theme(colors.red.500 / 50% x)', 'theme(colors.a.b.c.1)', 'theme(colors.red-500.x)', 'theme(colors.red+500)',
  'theme(screens.md)', 'theme(screens.2xl)', "theme('colors.red.500')", 'theme("spacing.4" / 50%)', "theme('a' 'b')", 'theme()', 'theme(', 'theme(1)', 'theme(--color-red)', 'theme(--color-red, blue)', 'theme(--color-red / 50%)', 'THEME(spacing.4)', 'themes(spacing.4)', 'theme(/*c*/spacing.4)', 'theme(colors.red.500 !important)',
  '--alpha(red / 50%)', '--alpha(var(--c) / 50%)', '--alpha(red)', '--alpha(#000 / 5)', '--alpha(theme(colors.red.500) / 50%)', '--spacing(4)', '--spacing(0.5)', '--spacing(4px)', '--spacing()', '--spacing(4 5)', 'calc(--spacing(4) + 1px)', 'calc(100vh - theme(spacing.16))', 'calc(theme(spacing.4)*2)', 'var(--x, theme(spacing.4))', 'var(--space)', 'var(--space) auto',
  'theme(spacing.4) theme(spacing[2.5])', '0 0 theme(spacing.1) theme(colors.red.500/10%)', '1px solid theme(colors.red.500)', 'linear-gradient(theme(colors.a.1), theme(colors.b.2))', 'theme(fontFamily.sans)', 'theme(fontFamily.sans), Arial', 'red', '1.5rem', 'rgb(theme(colors.a.1))',
];
const properties = ['color', 'margin', 'margin-left', 'padding', 'width', 'max-width', 'background', 'background-color', 'border', 'box-shadow', 'font-family', 'font-size', 'height', 'top', '--x', 'colr', 'gap'];
const imports = [
  'source("..")', 'source(none)', 'source()', 'source( "a" )', 'source(a b)', 'source("a" "b")', 'SOURCE("a")', 'source', 'prefix(tw)', 'prefix("tw")', 'prefix()', 'prefix', 'prefix(a) prefix(b)', 'layer', 'layer(a)', 'layer(a.b)', 'layer()', 'layer(a b)', 'layer(1)', 'LAYER', 'Layer(a)',
  'supports(display: flex)', 'supports((display: flex))', 'supports(not (display: flex))', 'supports(selector(a))', 'supports()', 'supports(a)', 'supports(display: flex) screen', 'supports(display:)', 'screen', 'print, screen', 'screen and (orientation: landscape)', '(min-width: 1px)', 'important', 'theme(static)', '"b"', '1', 'source("a") prefix(tw) layer(u)', 'layer(u) source("a") supports(color: red) screen', 'supports(color: red) layer(a)', 'screen prefix(tw)', '',
];
const blocks = ['', ' ', 'color: red', 'color: red; & span { color: blue; }', '& span { color: blue; } color: red', '.a { color: blue; }', 'display: unset;', 'colr: 1px;', '--x: 1; --x-*: initial', '--*: initial;', '--color-*: initial; --color-a: red', '--x-* : initial', '--x-*initial', '--x*: 1', '--x-*-y: 1', '-x-*: 1', 'x-*: 1', '*zoom: 1', '--x-*: 1 !important', '--x: 1 !IMPORTANT', 'color: red !IMPORTANT', 'color: red !ie', '@apply flex;', '@slot;', '@slot', '@slot x;', '&:hover { @slot; }', '@media (hover: hover) { &:hover { @slot; } }', '@keyframes f { from { opacity: 0 } 50% { opacity: .5 } to { opacity: 1 } }', '@KEYFRAMES f { from { colr: 0 } }', '@-webkit-keyframes f { from { opacity: 0 } }', 'themes: light --default, dark --prefersdark;', 'a: { b: c }', '/* c */', 'a', '}', '{', ';', '@variant dark { color: red; }', '@variant hover { @variant focus { color: red } }', 'color: theme(colors.red.500)', '--a: theme(colors.red.500);', '@layer x { a { color: red } }'];
const rules = {
  tailwind: ['base', 'components', 'utilities', 'variants', 'base components', 'x', '"base"', ''],
  config: ['"tailwind.config.js"', "'a'", 'a', 'url(a)', '"a" "b"', ''],
  plugin: ['"daisyui"', 'daisyui', '"a" b', ''],
  theme: ['', 'inline', 'static', 'inline static', 'reference', 'default inline'],
  source: ['"../a"', 'not "../a"', 'inline("a")', 'not inline("a")', 'a', '10', 'none', 'inline(a)', '"a" "b"', ''],
  utility: ['font-mono', 'tab-*', 'tab- *', 'tab-**', '*', 'tab-* extra', 'tab-1.5', '"a"', '2xl', ''],
  variant: ['dark', 'hover', 'dark hover', '*', 'data-[a]', ''],
  'custom-variant': ['dark (&:where(.dark, .dark *))', 'dark', 'dark &:hover', '(a)', '"dark" (a)', 'dark (a) (b)', 'dark (a', 'dark(a)', 'dark (&:where([data-theme="x"] *))', '*', ''],
  slot: ['', 'x'],
  reference: ['"../app.css"', 'app', ''],
  media: ['screen(sm)', 'screen(sm) and (min-width: 1px)', 'screen()', 'screen("sm")', 'screen(sm md)', 'not screen(sm)', 'SCREEN(sm)', 'theme(screens.md)', '(min-width: theme(screens.md))', '(width >= theme(screens.md))', 'screens(sm)'],
  layer: ['base', 'theme, base', 'components'],
  keyframes: ['fade', '"fade"', ''],
  container: ['(min-width: 1px)', 'screen(sm)'],
  supports: ['(display: flex)', 'screen(sm)', '(color: theme(colors.red.500))'],
  screen: ['md'],
  apply: ['flex', 'hover:flex !important'],
};
const places = [css => css, css => `a { ${css} }`, css => `@layer base { * { ${css} } }`, css => `@utility x { ${css} }`, css => `@theme { ${css} }`, css => `@variant dark { ${css} }`, css => `a { b: c; ${css} d: e }`];

export function tailwindTexts(count) {
  const texts = [];
  for (const classes of applied) texts.push(`a { @apply ${classes}; }`, `a { @apply ${classes} }`, `@layer base { a { @apply mt-1 ${classes}; color: red } }`);
  for (const value of values) {
    texts.push(...properties.map(property => `a { ${property}: ${value}; }`));
    texts.push(`:root { --space: ${value}; --c: red } a { margin: var(--space); color: var(--c) } b { padding: 1px var(--space) }`, `@utility x { color: ${value}; margin: ${value} }`, `@theme { --a: ${value}; margin: ${value} }`, `@font-face { src: ${value} }`);
  }
  for (const given of imports) texts.push(`@import "a" ${given};`, `@import url(a) ${given};`, `@import url("a")${given}`, `@import "a" ${given} {}`);
  for (const [name, preludes] of Object.entries(rules)) {
    for (const prelude of preludes) {
      texts.push(`@${name} ${prelude};`, `a { @${name} ${prelude}; }`, `@${name.toUpperCase()} ${prelude} { color: red }`, `@${name} ${prelude}`);
      texts.push(...blocks.map(block => `@${name} ${prelude} { ${block} }`));
    }
  }
  for (const block of blocks) texts.push(...places.map(place => place(block)));
  let seed = 20261225;
  const random = below => {
    seed = (Math.imul(seed ^ (seed >>> 15), 2246822519) + 0x9e3779b9) | 0;
    return ((seed ^ (seed >>> 13)) >>> 0) % below;
  };
  const seeds = texts.length;
  const pick = list => list[random(list.length)];
  const symbols = ['!', '*', '/', ':', '.', '[', ']', '(', ')', '{', '}', ';', ' ', ',', '@apply ', 'theme(', '--', '.5', '50%', '&', '"', '/**/', '\n', 'important', '2xl', '#', '\\'];
  while (texts.length < seeds + count) {
    const kind = random(4);
    if (kind === 0) {
      const classes = Array.from({ length: 1 + random(5) }, () => pick(applied)).join(pick([' ', ' ', '\n  ', '']));
      texts.push(pick(places)(`@apply ${classes};`));
      continue;
    }
    const a = texts[random(seeds)];
    const at = random(a.length + 1);
    if (kind === 1) texts.push(a.slice(0, at) + pick(symbols) + a.slice(at));
    else if (kind === 2) texts.push(a.slice(0, at) + a.slice(at + 1 + random(4)));
    else {
      const b = texts[random(seeds)];
      texts.push(a.slice(0, at) + b.slice(random(b.length + 1)));
    }
  }
  return [...new Set(texts)];
}

// tailwindSyntax: what `extend` (tailwind3 or tailwind4 of tailwind-csstree) adds to `defaults`, css-tree's
// definitions, as veslint's resolver writes it: an object that names the package in the place of each of its
// parsers.
export function tailwindSyntax(extend, defaults) {
  const written = value => {
    if (typeof value === 'function') return { function: 'tailwind-csstree' };
    if (Array.isArray(value)) return value.map(written);
    return typeof value === 'object' && value !== null ? Object.fromEntries(Object.entries(value).map(([key, item]) => [key, written(item)])) : value;
  };
  const syntax = {};
  for (const [key, items] of Object.entries(extend(defaults))) {
    if (typeof items !== 'object' || items === null) continue;
    const added = Object.entries(items).filter(([name, item]) => item !== defaults[key]?.[name]);
    if (added.length) syntax[key] = written(Object.fromEntries(added));
  }
  return syntax;
}

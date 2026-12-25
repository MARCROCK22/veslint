// tools/gen_browserslist_cases.mjs [--all] > tests/browserslist_cases.txt: queries and what the browserslist
// 4.30.0 of build/eval/spider-byte selects with them at a given date, for browserslist/browserslist_test.v.
// Each line has the queries (JSON), `desktop` with mobileToDesktop, and the versions, `error`, or for a long
// result how many there are, their CRC-32 and the first and last ones. The committed file is the one of no
// arguments; `--all` adds every region and every feature.
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { crc32 } from 'node:zlib';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/eval/spider-byte/node_modules');
const browserslist = createRequire(path.join(modules, 'eslint-plugin-unicorn/package.json'))('browserslist');
const listed = kind => fs.readdirSync(path.join(modules, 'caniuse-lite/data', kind)).map(file => file.replace('.js', ''));
const every = process.argv.includes('--all');
const some = (list, step) => (every ? list : list.filter((_, index) => index % step === 0));
process.env.BROWSERSLIST_NOW = '2026-12-01T10:20:30Z';
process.chdir('/');

const queries = [
  'defaults', 'dead', 'not dead', '> 1%', '>1%, not dead', '> 0.5%, last 2 versions, Firefox ESR, not dead', '>= 0%', '< 0.01%', '<= 0%', '> .5%', '>= 5%', '>5', '> 101%',
  'last 1 version', 'last 2 versions', 'last 2 major versions', 'last 100 versions', 'last 200 major versions', 'last 0 versions', 'last 0 major versions', 'last 5 versions', 'last 70 versions',
  'last 2 chrome versions', 'last 2 Chrome major versions', 'last 3 android versions', 'last 140 android versions', 'last 2 op_mob versions', 'last 70 op_mob versions', 'last 80 op_mob major versions',
  'last 2 safari versions', 'last 3 safari major versions', 'last 2 ios versions', 'last 3 iOS major versions', 'last 2 and_chr versions', 'last 40 and_ff versions', 'last 2 ie_mob versions',
  'last 2 electron versions', 'last 3 electron major versions', 'last 400 electron major versions', 'last 2 node versions', 'last 2 node major versions', 'last 1000 node versions', 'last 2 nope versions', 'last 2 op_mini versions', 'last 1 op_mini major version',
  'unreleased versions', 'unreleased chrome versions', 'unreleased safari versions', 'unreleased electron versions', 'unreleased nope versions', 'unreleased and_chr versions', 'unreleased android versions',
  'last 1 year', 'last 2 years', 'last 0.5 years', 'last 1.25 years', 'last 30 years', 'since 2020', 'since 2020-06', 'since 2020-06-15', 'since 2020-02-31', 'since 2020-13', 'since 99', 'since 2025-1-1', 'since 0', 'since 2021-00',
  'baseline 2015', 'baseline 2014', 'baseline 2020', 'baseline 2024', 'baseline 2026', 'baseline 2030', 'baseline 0020', 'baseline 20', 'baseline 5', 'baseline 0', 'baseline 123', 'baseline 20260', 'baseline 999999', 'baseline 70',
  'baseline newly available', 'baseline widely available', 'Baseline Widely Available', 'baseline widely available on 2024-06-01', 'baseline widely available on 2018-01-29', 'baseline widely available on 2018-01-28', 'baseline widely available on 2025-08-31', 'baseline widely available on 2024-02-31', 'baseline widely available on 2024-13-01', 'baseline widely available on 2024-01-32', 'baseline newly available on 2024-06-01',
  'baseline 2022 with downstream', 'baseline 2022 including kaios', 'baseline 2022 with downstream including kaios', 'baseline 2014 with downstream including kaios', 'baseline widely available with downstream', 'baseline newly available with downstream including kaios', 'baseline newly available including kaios', 'baseline', 'baseline with downstream', 'baseline  with downstream',
  '> 1% in US', '>= 0.1% in es', '> 0% in alt-EU', '< 0.1% in alt-as', '<= 0% in ES', '> 1% in XX', '> 1% in alt-xx', '> 1% in my', '> 1% in my stats', '> 1% in browserslist-config-nope stats', '> 1% in nope stats', '> 1%  in  alt-an', '>= 0.02041% in alt-an',
  'cover 90%', 'cover 99.5%', 'cover 100%', 'cover 0%', 'cover .5%', 'cover 90% in US', 'cover 95% in alt-eu', 'cover 99% in FR', 'cover 90% in my stats', 'cover 90% in nope stats', 'cover 100% in VA', 'cover 90% in xx',
  'supports es6-module', 'supports es6-module-dynamic-import', 'fully supports css-grid', 'partially supports css-grid', 'FULLY supports css-grid', 'supports nope', 'supports ES6', 'supports es6', 'not supports es6', 'supports css-variables and last 2 versions', 'defaults and supports es6-module', 'defaults and fully supports es6-module and not op_mini all', 'supports webp', 'supports payment-request',
  'electron 1.0-4.0', 'electron 1.0 - 4.1.2', 'electron 1.99-4.0', 'electron 3-5', 'electron 1.6.1-1.8', 'electron > 20', 'electron >= 20.1', 'electron <1', 'electron <= 1.7.5', 'electron 30', 'electron 30.0', 'electron 30.0.1', 'electron 1.7.5', 'electron 999', 'electron 3.7',
  'node 4-6', 'node 4.1 - 6.0.5', 'node 8.', 'node >= 20', 'node >20', 'node > 20.1.2', 'node <4', 'node <= 0.12', 'node >4.0.0', 'node 20', 'node 20.1', 'node 20.1.0', 'node 20.1.99', 'node 99', 'node 0', 'node 0.10', 'node >= 22.x', 'maintained node versions', 'node 8.-9.', 'node 10 - 8',
  'chrome 50-55', 'ie 6-8', 'ie 5.5-7', 'safari 10-12', 'ios 9-11', 'ios_saf 9.0-10.2', 'samsung 4-6', 'opera 9.5-10', 'nope 1-2', 'op_mini 1-2', 'android 4-40', 'and_chr 1-2', 'opera 10.1-12',
  'chrome > 150', 'chrome >= 150', 'chrome<20', 'chrome <= 20', 'Chrome >= 99.5', 'ios >= 15.6', 'ios > 15.7', 'ios < 9.3', 'ios <= 9.2', 'ios_saf >= 26', 'safari >= 26', 'firefox >= esr', 'firefox > ESR', 'ff < esr', 'chrome >= esr', 'nope > 1', 'chrome >= .', 'op_mini > 1', 'edge >= 79', 'opera >= 10', 'opera < 10', 'samsung >= 7.3', 'android > 4.3', 'and_chr >= 0', 'baidu >= 0',
  'LAST 2 VERSIONS', 'DEAD', 'la\u017Ft 2 versions', 'blac\u212Aberry 7', 'blackberry 7',
  'firefox esr', 'FF ESR', 'fx esr', 'chrome esr', 'op_mini all', 'OperaMini all', 'chrome all', 'phantomjs 1.9', 'phantomjs 2.1', 'phantomjs 3',
  'chrome 100', 'Chrome 100', 'chrome 100.0', 'chrome 5000', 'ie 11', 'ie 11.0', 'Explorer 8', 'ios 9', 'ios 9.0', 'ios 9.1', 'ios 9.2', 'ios 9.3', 'ios 8.4', 'ios_saf 15.7', 'ios 15.6-15.8', 'safari TP', 'safari tp', 'safari 10', 'safari 10.0', 'safari 10.1', 'and_chr 50', 'and_ff 10', 'and_uc 1', 'op_mob 10', 'op_mob 80', 'op_mob 60', 'opera 9.5', 'opera 9.6', 'opera 10', 'opera 10.0', 'opera 12.1', 'opera 12', 'samsung 4', 'samsung 4.0', 'samsung 5', 'samsung 5.2', 'samsung 5.4', 'android 4.4', 'android 4.4.3', 'android 100', 'kaios 2.5', 'kaios 3.0', 'bb 10', 'BlackBerry 7', 'ie_mob 11', 'edge 0', 'chrome 0', 'qqandroid 1', 'chrome .', 'chrome 1..2',
  'chrome', 'nope', 'node', '', ' ', 'chrome 1 2', 'not', 'not ', 'not chrome 50', 'last 2 versions not dead', 'last versions', 'browserslist config', 'extends browserslist-config-nope', 'extends nope', 'extends @a/browserslist-config-b', 'extends browserslist-config-a.b',
  'chrome 50, chrome 51 and chrome 51', 'chrome > 50 and chrome < 60', 'chrome > 50 and not chrome > 60', 'chrome > 50 or firefox > 160 and not chrome 100', 'chrome > 50 AND chrome < 60 OR ie 11', 'chrome 50,chrome 51', ',chrome 50', 'chrome 50,', 'chrome 50, ', 'chrome 50 and', ' and chrome 50', ' chrome 50 ', 'chrome 50 and and chrome 50', 'chrome 50 or', 'chrome 50,,chrome 51', 'chrome\t50', 'chrome 50\nor chrome 51', 'chrome 50\nchrome 51', 'chrome 50 and  chrome 50',
  'safari TP, safari 26, safari 18', 'safari 10, safari TP, safari 15.4, safari 12', 'last 5 safari versions, safari TP, last 5 chrome versions', 'safari >= 5, safari TP', 'supports es6 and safari > 10', 'supports es6, safari TP', 'unreleased versions, > 0.01%', 'last 9 versions, unreleased versions', 'last 40 versions, unreleased versions, supports webp', 'safari TP, last 60 versions', 'supports css-grid, unreleased versions, not chrome > 100',
  [], [''], ['> 1%', 'not dead'], ['last 2 versions', 'not ie 11', 'chrome 50'], ['chrome 50', 'and chrome 50'], ['chrome 50 and', 'chrome 50'], ['chrome 50 or', 'chrome 51'], ['chrome > 50,', 'not chrome > 60'], ['chrome 50', '', 'chrome 51'], ['not chrome 50'], ['chrome 50 and'], ['ie 11', 'chrome 50', 'and', 'chrome 50'], ['>0.2%', 'iOS 14', 'not dead', 'not op_mini all'], ['chrome 100', 'safari TP', 'firefox 100', 'safari 15'],
];
for (const region of some(listed('regions'), 12)) queries.push(`>= 0.05% in ${region}`, `cover 97% in ${region}`, `<= 0.03% in ${region}`);
for (const feature of some(listed('features'), 12)) queries.push(`supports ${feature}`, `fully supports ${feature}`);

const lines = [];
for (const query of queries) {
  for (const mobileToDesktop of [false, true]) {
    let result;
    try {
      const versions = browserslist(query, { mobileToDesktop, env: 'production' });
      const text = versions.join(', ');
      result = text.length <= 160 ? text : `${versions.length} ${crc32(text).toString(16)} ${versions[0]}, ${versions.at(-1)}`;
    } catch (error) {
      if (error.name !== 'BrowserslistError' && !/Cannot find module/.test(error.message)) throw error;
      result = 'error';
    }
    lines.push(`${JSON.stringify(query)}\t${mobileToDesktop ? 'desktop' : ''}\t${result}`);
  }
}
console.log(lines.join('\n'));

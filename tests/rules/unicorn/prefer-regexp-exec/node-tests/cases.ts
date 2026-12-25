const text = 'foo';
export const match = text.match(/(?<letter>f)(oo)/);
export const exists = Boolean(text.match(/foo/));
JSON.stringify({ match: { ...match }, exists });

export const divisions = [
  6/"2".match(/2/),
  6/ "2".match(/2/),
  6/
"2".match(/2/),
  6/ /* keep */"2".match(/2/),
  6/("2").match(/2/),
  6/"2"["match"](/2/),
];

export function hoisted() {
  const match = 'foo'.match(regexp); var regexp = /foo/; return match;
}
export function hoistedInFunction() {
  const match = run(); var regexp = /foo/; function run() { return 'foo'.match(regexp); } return match;
}
export function hoistedFlags() {
  const regexp = new RegExp(/foo/g, flags); var flags = 'i'; return 'foofoo'.match(regexp);
}
export function hoistedText() {
  const match = run(); var text = 'foo'; function run() { try { return text.match(/foo/); } catch { return 'fallback'; } } return match;
}
export function hoistedReady() {
  const match = run(); var ready = true; function run() { let text = ready ? 'foo' : undefined; try { return text.match(/foo/); } catch { return 'fallback'; } } return match;
}
export function flags() {
  const none = new RegExp('(?<letter>a)(b)', '');
  const ignoreCase = new RegExp('(?<letter>a)(b)', 'i');
  const sticky = new RegExp('(?<letter>a)(b)', 'dy');
  const text = 'ab ab';
  return [text.match(none), text.match(ignoreCase), text.match(sticky)];
}
export function sticky() {
  const regexp = /(?<letter>a)(b)/dy;
  const text = 'abab';
  const matches = [];
  for (let index = 0; index < 3; index++) {
    const match = text.match(regexp);
    matches.push({ match: match && { ...match }, lastIndex: regexp.lastIndex });
  }
  return matches;
}
export function once() {
  let calls = 0;
  /** @returns {string} */
  function read() {
    calls++;
    return 'foo';
  }
  const regexp = /(f)(oo)/y;
  return [read().match(/f(o+)/), read().match(RegExp(regexp)), calls];
}
text.match(/f/)[0].match(/f/);
const pattern = /a/g;
export function copies(pattern) {
  return ['aa'.match(new RegExp(pattern)), 'aa'.match(new RegExp(pattern, undefined)), 'aa'.match(RegExp(pattern)), 'aa'.match(RegExp(pattern, undefined))];
}
copies(pattern);
export function frozen() {
  const regexp = /unfrozen/;
  /** @returns {string} */
  function read() {
    return Object.isFrozen(regexp) ? 'frozen' : 'unfrozen';
  }
  return read().match(Object.freeze(regexp));
}
String(record()).match((tag``, /a/));
String(record()).match(new RegExp((tag``, "a")));

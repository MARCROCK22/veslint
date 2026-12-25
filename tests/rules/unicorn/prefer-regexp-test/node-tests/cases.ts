declare const object: { value: string } | undefined;
declare let a: string, foo: string, q: boolean;
const regexp = /unfrozen/;
/** @returns {string} */
function read() {
  return Object.isFrozen(regexp) ? 'frozen' : 'unfrozen';
}
Boolean(read().match(RegExp(Object.freeze(regexp))));

let calls = 0; function getPattern() {calls++; return /./;}
[Boolean(object?.value.match(getPattern()).length), calls];

a;
foo.search(/b/) >= 0;
  foo.search(/b/) >= 0;
const b = 1; foo.search(/b/) >= 0;
if (q) foo();
foo.search(/b/) >= 0;

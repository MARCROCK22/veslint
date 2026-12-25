declare const x: number, _: any, lodash: any, underscore: any, box: { x: number };
declare function call(): number;
Number.isInteger(x);
Number.isInteger();
Number.isInteger(x, 1 as never);
Number.isInteger?.(x);
Number?.isInteger(x);
Number['isInteger'](x);
Number /* kept */.isInteger(x);
(Number.isInteger)(x);
const ref = Number.isInteger;
_.isInteger(x);
lodash.isSafeInteger(x);
underscore.isInteger((x, 1));
_.isInteger(...[x]);
_.isInteger(x, 1);
_.isInteger(/* gone */ x);
_.isInteger((/* gone */ x));
_.isInteger(box /* kept */.x);
_.isFinite(x);
x % 1 === 0;
0 === x % 1;
x % 1 == 0;
x % 1 !== 0;
x % 2 === 0;
(x % 1) === 0;
(x + 1) % 1 === 0;
x + 1 % 1 === 0;
call() % 1 === 0;
(x, 1) % 1 === 0;
x /* gone */ % 1 === 0;
Math.floor(x) === x;
x === Math.floor(x);
Math.trunc(x) === x;
Math.round(x) === x;
Math.floor(box.x) === box['x'];
Math.floor(x) === box.x;
Math.floor?.(x) === x;
Math.floor(x, 1 as never) === x;
Math.floor(x) == x;
Math.floor(/* gone */ x) === x;
Math.trunc(x) === Math.floor(x);
Math.floor(x as number) === x;
0 % 1 === 0;
_.isInteger(x) % 1 === 0;
const text = 'ñ 😀' + (x % 1 === 0);
function keyword() {
  if (x) return(x) % 1 === 0;
  return x % 1 === 0;
}
typeof(x) % 1 === 0;
function shadowed(Number: any, Math: any) {
  return [Number.isInteger(x), _.isInteger(x), x % 1 === 0, Math.floor(x) === x];
}
{
  const Number = 1;
  x % 1 === 0;
}
function shadowedMath(Math: any) {
  return Math.floor(x) === x;
}

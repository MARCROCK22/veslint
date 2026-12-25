// unicorn/require-number-to-fixed-digits-argument: `toFixed()` is given its digits.
declare const n: number;
declare const box: { value: number };

const s1 = n.toFixed();
const s2 = box.value.toFixed( );
const s3 = (n as number).toFixed();
const s4 = n?.toFixed();

// Not reported.
const z1 = n.toFixed(2);
const z2 = n.toFixed?.();
const z3 = new Foo().toFixed();
const z4 = n['toFixed']();
class Foo {
  toFixed() {
    return '';
  }
}

// 81.0.2: only the `toFixed` of a number, by its type.
declare const library81: { Decimal: new (value: number) => { toFixed(places?: number): string } };
const decimal81 = new library81.Decimal(1), alias81 = decimal81;
alias81.toFixed();
const own81 = { toFixed(style = 'currency') { return style; } };
own81.toFixed();
const boxed81 = new Number(1);
boxed81.toFixed();
const number81 = 14.25;
number81.toFixed();

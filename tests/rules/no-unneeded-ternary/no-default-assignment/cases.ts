declare const a: any, b: any, c: any;
declare function f(): any;
// Reported and fixed.
const one = a ? a : b;
const two = (a) ? (a) : (b);
const three = a ? a : f();
const four = a ? a : b ? c : 1;
const five = a ? a : (b, c);
const six = a ? a : (b = c);
const seven = a ? a : () => b;
const eight = a ? a : b ?? c;
const nine = a ? a : (b ?? c);
const ten = a ? a : b || c;
const eleven = a ? a : b && c;
const twelve = a ? a : b + c;
const thirteen = a ? a : { b };
const fourteen = a ? a : ((b ? 1 : 2));
const fifteen = a ? a : /* comment */ b;
async function* sixteen() {
  a ? a : yield b;
  a ? a : await b;
  a ? a : import('x');
}
const seventeen = a ? a : class {};
// The TypeScript wrappers.
const wrapped = a ? a : b as any;
const wrapped2 = a ? a : <any>b;
const wrapped3 = a ? a : b!;
const wrapped4 = a ? a : (b satisfies any);
const wrapped5 = a ? a : b<string>;
const boolean = a ? true : false;
// Not reported.
const no = a.b ? a.b : c;
const no2 = a ? b : a;
const no3 = a! ? a : b;
const no4 = a ? a! : b;
const no5 = !a ? a : b;
export { one, two, three, four, five, six, seven, eight, nine, ten, eleven, twelve, thirteen, fourteen, fifteen, sixteen, seventeen, wrapped, wrapped2, wrapped3, wrapped4, wrapped5, boolean, no, no2, no3, no4, no5 };

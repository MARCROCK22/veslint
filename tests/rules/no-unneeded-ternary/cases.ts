declare const a: any, b: any, c: any;
declare function f(): any;
// Reported and fixed: a boolean.
const one = a ? true : false;
const two = a ? false : true;
const three = a === b ? true : false;
const four = a === b ? false : true;
const five = a !== b ? false : true;
const six = a == b ? false : true;
const seven = a != b ? false : true;
const eight = a < b ? false : true;
const nine = a < b ? true : false;
const ten = !a ? true : false;
const eleven = !a ? false : true;
const twelve = a instanceof b ? true : false;
const thirteen = 'x' in a ? false : true;
const fourteen = f() ? true : false;
const fifteen = (a && b) ? true : false;
const sixteen = a || b ? false : true;
const seventeen = (a, b) ? true : false;
const eighteen = (a === b) ? false : true;
const nineteen = ((a /* x */ === /* y */ b)) ? false : true;
const twenty = (a = b) ? true : false;
const twentyOne = a + b ? true : false;
const twentyTwo = a?.b ? true : false;
const twentyThree = new a ? true : false;
const twentyFour = `${a}` ? false : true;
const twentyFive = (() => a) ? true : false;
const twentySix = a++ ? true : false;
const twentySeven = typeof a ? true : false;
const twentyEight = (a ? b : c) ? true : false;
const twentyNine = (a)===(b) ? false : true;
const thirty = a ** b ? true : false;
const thirtyOne = a.b === (a.c === b) ? false : true;
const thirtyTwo = a ? (true) : (false);
// The TypeScript wrappers, which ESLint gives the lowest precedence.
const wrapped = a as any ? true : false;
const wrapped2 = (a as any) ? false : true;
const wrapped3 = a! ? true : false;
const wrapped4 = <any>a ? true : false;
const wrapped5 = (a satisfies any) ? true : false;
const wrapped6 = (a === b)! ? false : true;
const wrapped7 = f<string>() ? true : false;
const wrapped8 = (a as any) === (b as any) ? false : true;
// Reported and fixed: the same value for a name.
const same = a ? true : true;
const same2 = a ? false : false;
const same3 = (a) ? true : true;
function same4() {
  return(a)?true:true;
}
function same5() {
  return a ? false : false;
}
function same6() {
  return[a?true:true];
}
const same7 = typeof(a)?true:true;
const same8 = `x${a?true:true}`;
// Reported and not fixed: the test may do something.
const effect = f() ? true : true;
const effect2 = a.b ? false : false;
const effect3 = a! ? true : true;
// Not reported.
const no = a ? a : b;
const no2 = a ? true : b;
const no3 = a ? 'true' : 'false';
const no4 = a ? (true as boolean) : false;
const no5 = a ? !0 : !1;
const no6 = a ? null : undefined;
const no7 = a ? <boolean>true : false;
type T<X> = X extends 1 ? true : false;
export { one, two, three, four, five, six, seven, eight, nine, ten, eleven, twelve, thirteen, fourteen, fifteen, sixteen, seventeen, eighteen, nineteen, twenty };
export { twentyOne, twentyTwo, twentyThree, twentyFour, twentyFive, twentySix, twentySeven, twentyEight, twentyNine, thirty, thirtyOne, thirtyTwo };
export { wrapped, wrapped2, wrapped3, wrapped4, wrapped5, wrapped6, wrapped7, wrapped8, same, same2, same3, same4, same5, same6, same7, same8 };
export { effect, effect2, effect3, no, no2, no3, no4, no5, no6, no7, T };

declare const a: any, b: any, c: any, d: any
const r1 = a && b || c
const r2 = (a && b) || c
const r3 = a || b && c
const r4 = a + b * c
const r5 = a + b - c
const r6 = a * b / c
const r7 = a % b * c
const r8 = a ** b * c
const r9 = a & b | c
const r10 = a & b && c
const r11 = a << b >> c
const r12 = a == b != c
const r13 = a < b === c
const r14 = a in b instanceof c
const r15 = a ?? (b || c)
const r16 = a ? b : c && d
const r17 = a && b ? c : d
const r18 = a + b ? c : d
const r19 = (a || b) ? c : d
const r20 = a ?? b ? c : d
const r21 = a ? b ? 1 : 2 : 3
const r22 = (a as any) + b * c
const r23 = <any>a + b * c
const r24 = a! + b! * c!
const r25 = /* x */ a /* y */ && /* z */ b || c
const r26 = a &&
  b ||
  c
const r27 = a + b * c - d / a
const r28 = a && b || c && d
const r29 = ñ + '𝒳' * ñ
const r30 = a * -b + c
const r31 = (a + b) * c
const r32 = ((a * b)) + c
const r33 = a + (b * c)
const r34 = a === b && c === d || a
const r35 = `${a && b || c}`
const r36 = a >>> b & c ^ d
const r37 = a - b + c - d
const r38 = a <= b && c
declare const ñ: any
if (a && b || c) {}
const r39 = a, r40 = b + c * d
class K { #p = 1; m(o: any) { return #p in o && a || b } }

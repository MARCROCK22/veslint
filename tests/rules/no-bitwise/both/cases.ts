declare let a: any, b: any;
a ^ b; a | b; a & b; a << b; a >> b; a >>> b; ~a;
a ^= b; a |= b; a &= b; a <<= b; a >>= b; a >>>= b;
a || b; a && b; a ?? b; a ||= b; a &&= b; a ??= b;
a + b; a ** b; a += b; !a; -a; typeof a; a < b;
a | b | 0;
a & b | 0 ^ ~~a;
(a | 0) as number;
a | 0x0; a | 0.0; a | -0; a | 0n; a | '0'; 0 | a; a | (0); a |= 0; a | null!; a | (0 as number);
~~a;
type Union = 'a' | 'b' & string;
enum Flags { A = 1 << 0, B = 1 << 1, AB = A | B, C = ~A }
class Local { x = a | b; static y = ~a; [a | b] = 1; method(p = a & b) {} }
function typed(x: string | number): x is string & 'a' { return (x as any) & 1 as any; }
const template = `${a | b}`;
a[a | b]?.(~b);
export {};

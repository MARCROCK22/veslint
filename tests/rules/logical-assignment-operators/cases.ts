declare let a: any;
declare let b: any;
declare const o: any;

// Reported with "always".
a = a || b;
a = a && b;
a = a ?? b;
o.p = o.p || b;
o['q'] = o['q'] ?? b;
a = a || b || 1;
a || (a = b);
a && (a = b);
o.p ?? (o.p = b);
const c = a || (a = b);
a = (a || b);

// Not reported.
a = b || a;
a = a + b;
a ||= b;
b || (a = b);

// A semicolon before the parentheses the fix leaves at the start of a statement (10.17.0).
declare function fn(): any;
fn()
a || (a = 0) || b
fn()
a || ((a) = b)
fn();
a || ((a) = b)
fn()
a && (a = b)
fn()
o.p ?? ((o.p) = b)

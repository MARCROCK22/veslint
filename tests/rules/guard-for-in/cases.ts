declare const o: any, f: any;
for (const x in o);
for (const x in o) {}
for (const x in o) { /* c */ }
for (const x in o) if (x) f();
for (const x in o) { if (x) f(); }
for (const x in o) { if (x) continue; f(); }
for (const x in o) { if (x) { continue; } f(); }
for (const x in o) { if (x) f(); else continue; f(); }
for (const x in o) { if (x) { f(); continue; } f(); }
for (const x in o) { if (x) { { continue; } } f(); }
for (const x in o) { f(); if (x) continue; }
for (const x in o) f(x);
for (const x in o) { f(x); }
for (const x in o) { type T = string; }
for (const x in o) { ; if (x) f(); }
for (const x in o) for (const y in o) f(x, y);
for (const x in o) { for (const y in o) { if (y) f(); } }
for (const x in o as any) x!;
for (o.x in o) { f(); }
outer: for (const x in o) { if (x) continue outer; f(); }
outer2: for (const x in o) { if (x) { continue outer2; } f(); }
for (const x in o) label: if (x) f();
for (const x in o) switch (x) {}
for (const x of o) f(x);
for (
  const x in o // c
) {
  f(x);
} // d
class Local {
  static { for (const x in o) f(x); }
  method() { for (const x in o) f(x); }
}
namespace Space { for (const x in o) f(x); }
export {};

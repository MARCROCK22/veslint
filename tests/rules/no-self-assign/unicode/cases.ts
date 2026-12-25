declare const o: { a: { b: number; é: number }; [key: string]: unknown };
// The white space of JavaScript is more than the one of ASCII (U+00A0, U+2003, U+FEFF, U+3000).
o.a . b = o.a.b;
o﻿.a　.é = o.a.é;
o[  'x' ] = o['x'];
o.a
  .b = o.a.b;
({ a: o.a .b } = { a: o.a.b });

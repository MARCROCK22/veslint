declare const a: boolean;
// The white space of JavaScript is more than the one of ASCII (U+00A0, U+2003, U+FEFF, U+3000).
A : while (a) {}
B:﻿{
  a;
}
C /* x */: while (a) {}
D:　/* x */ while (a) {}
É　:　while (a) {}
function f() {
  E: 'use strict';
}
f();

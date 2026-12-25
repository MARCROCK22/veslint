declare const test: boolean;
declare let let_: number[];
// The white space of JavaScript is more than the one of ASCII (U+00A0, U+2003, U+FEFF, U+3000).
export function f(a: number[], é: { x: number }) {
  if (test) {
    a[0] = 1;
  } else {
    a[0]﻿= 2;
  }
  if (test) {
    é .x = 1;
  } else {
    é.x = 2;
  }
  let_ = a;
}

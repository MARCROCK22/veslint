declare const a: boolean;
// The white space of JavaScript is more than the one of ASCII (U+00A0, U+2003, U+FEFF, U+3000).
A: while (a) {
  break A;
}
B: while (a) {
  break  B;
}
C: while (a) {
  continue﻿C;
}
D: while (a) {
  break /* x */ D;
}
É: while (a) {
  break　É;
}

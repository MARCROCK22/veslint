declare let x: number, y: number;
declare function next(): number;
while (true) {
  if (x > 1) break;
  next();
}
while (true) {
  if (!x) {
    break;
  }
  next();
}
while (true) { if (x) break; next(); }
while (true) { if (x) break; }
for (;;) {
  if (x === 1) break;
  next();
}
for (; true; ) {
  if (x == 1) break;
  next();
}
for (; x; ) {
  if (x) break;
}
for (let i = 0; ; ) {
  if (i) break;
}
do {
  if (x) break;
  next();
} while (true);
do {
  if (x) break;
  next();
} while (true) /* gone */
do {
  if (x) break;
  next();
} while (true); // gone
do { if (!(x && y)) break; next(); } while (true)
while (x) {
  if (y) break;
}
while (true) {
  if (x) break;
  else next();
}
while (true) {
  next();
  if (x) break;
}
while (true) {
  if (x) break;
  if (y) break;
}
while (true) {
  if (x) break;
  for (;;) { break; }
  switch (x) { case 1: break; }
  const inner = function () { while (y) break; };
}
while (true) {
  if (x) break;
  { if (y) { break; } }
}
label: while (true) {
  if (x) break;
}
label2: while (true) {
  if (x) break label2;
}
while (true) {
  if (x) { next(); break; }
}
while (true) {
  if (later) break;
  const later = 1;
}
while (true) {
  if (hoisted) break;
  var hoisted = 1;
}
while (true) {
  if (fn()) break;
  function fn() { return 1; }
}
while (true) {
  if ((() => inside)()) break;
  let inside = 1;
}
while (true) {
  if (eval('x')) break;
}
while (true) {
  if (x) break; // gone
  next();
}
while (true) {
  // gone
  if (x) break;
  next();
}
while (true) {
  if (x) break;
  // kept
  next(); // kept
}
while (true) {
  if (/* gone */ x) break;
}
while (true) {
  if ((x, y)) break;
}
while (true) {
  if (x = 1) break;
}
while (true) {
  if (!(x, y)) break;
}
while ((true)) {
  if (x ? y : 1) break;
}
while (true)
{
  if ('ñ 😀' === String(x)) break;
}
while (true) {
  if (x) break
  ;[1].map(next)
}
while (true) {
  if (x) break
  'use strict'
}
while (true) while (true) {
  if (x) break;
}
while (true) {
  if (x) break;
}
if (x) while (true) { if (y) break; } else next();
while (!!true) {
  if (x) break;
}
while (1) {
  if (x) break;
}

declare const a: any, b: any;
// 21 paths.
function many(x: number) {
  if (x === 0) a();
  if (x === 1) a();
  if (x === 2) a();
  if (x === 3) a();
  if (x === 4) a();
  if (x === 5) a();
  if (x === 6) a();
  if (x === 7) a();
  if (x === 8) a();
  if (x === 9) a();
  if (x === 10) a();
  if (x === 11) a();
  if (x === 12) a();
  if (x === 13) a();
  if (x === 14) a();
  if (x === 15) a();
  if (x === 16) a();
  if (x === 17) a();
  if (x === 18) a();
  if (x === 19) a();
}
// 20 paths.
function enough(x: number) {
  if (x === 0) a();
  if (x === 1) a();
  if (x === 2) a();
  if (x === 3) a();
  if (x === 4) a();
  if (x === 5) a();
  if (x === 6) a();
  if (x === 7) a();
  if (x === 8) a();
  if (x === 9) a();
  if (x === 10) a();
  if (x === 11) a();
  if (x === 12) a();
  if (x === 13) a();
  if (x === 14) a();
  if (x === 15) a();
  if (x === 16) a();
  if (x === 17) a();
  if (x === 18) a();
}
type Conditional<T> = T extends string ? 1 : T extends number ? 2 : 3;

declare const other: any;
// Reported: a property of a parameter is written.
function props(a: any, b: any, c: any) {
  a.x = 1;
  a.x.y.z += 1;
  a['x']++;
  --a.x;
  delete a.x;
  delete a.x.y[other];
  a.x() .y = 1;
  a().x = 1;
  (a ? a : b).x = 1;
  (a || b).x = 1;
  [a.x, ...b.y] = [1];
  ({ x: a.x, ...b.rest } = other);
  ({ x: a.x = 1 } = other);
  for (a.x of [1]) {}
  for (a.x in {}) {}
  for (const [i = (a.x = 1)] of [[1]]) {}
  (a as any).x = 1;
  a!.x = 1;
  (<any>a.x) = 1;
  (a.x satisfies any) = 1;
  delete a?.x;
  (a?.x).y = 1;
  (other as typeof a).x = 1;
  (other as Record<string, typeof c>).x = 1;
  `${a}`.x = 1;
  [a][0].x = 1;
  ({ a }).a.x = 1;
  ({ b: a }).b.x = 1;
  (a, b).x = 1;
  (other, a).x = 1;
  new a().x = 1;
  other`${a}`.x = 1;
  (class extends a {}).x = 1;
  (<T extends typeof a>(x: T) => x as any).x = 1;
  a = 1;
}
// Not reported.
function clean(a: any, b = a) {
  other[a.x] = 1;
  other[a].x = 1;
  other(a.x).y = 1;
  other(a).x = 1;
  ({ [a.x]: other.x } = {} as any);
  (a.x ? other : other).x = 1;
  other.x = a.x;
  a.x;
  -a.x;
  typeof a.x;
  void a.x;
  for (other.x of a.x) {}
  for (const x of a) x.y = 1;
  (() => a.x).x = 1;
  (function () {
    a.x;
  }).x = 1;
  const { x } = a;
  x.y = 1;
  if (a.x) {
    other.x = 1;
  }
  delete other[a.x];
  return { x: a.x };
}
class C {
  constructor(private state: any) {
    state.x = 1;
    this.state.x = 1;
  }
}
enum E {
  A = ((a: any) => (a.x = 1))({}),
}
export { props, clean, C, E };

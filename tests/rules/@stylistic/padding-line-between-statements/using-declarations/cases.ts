async function f() {
  using a = b
  using c = d
  await using e = f
  f()
  await using g = h
  const i = 1
}
declare const b: any, d: any, h: any

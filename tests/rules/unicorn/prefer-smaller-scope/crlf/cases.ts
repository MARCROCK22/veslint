export {};
type Value = {
  value: number;
};
function foo() {
  let a;
  if (Math.random()) {
    a = {} as Value;
    return a;
  }
  const b = 1;
  if (Math.random()) {
    return b;
  }
}

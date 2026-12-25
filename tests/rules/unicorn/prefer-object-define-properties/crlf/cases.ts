declare const foo: any;
function run() {
  Object.defineProperty(foo, 'a', {
    value: 1,
  });
  Object.defineProperty(foo, 'b', {value: 2});
}

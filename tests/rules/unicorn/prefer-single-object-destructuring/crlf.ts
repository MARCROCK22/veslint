declare function getFoo(value?: unknown): { bar: number; baz: string };
function useFoo() {
  const foo = getFoo({
    bar: 1,
  });
  const { bar } = foo;
  return bar;
}
const source = getFoo();
const { bar } = source;
const { baz,
} = source;
export { bar, baz, source, useFoo };

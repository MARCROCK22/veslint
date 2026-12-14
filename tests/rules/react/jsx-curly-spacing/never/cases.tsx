declare const App: any;
declare const foo: any;
export const a = <App foo={ foo} bar={foo } baz={{ a: 1 }} qux={ { a: 1 }} />;
export const b = <App foo={
  foo
} bar={ /* a */
  foo
  /* b */
} baz={
  /* a */ foo}>{ foo }</App>;

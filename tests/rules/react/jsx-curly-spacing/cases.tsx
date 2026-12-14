declare const App: any;
declare const foo: any;
export const a = <App foo={ foo } bar={foo} {...foo } { ...foo}>{ foo }</App>;
export const b = <App foo={
  foo
} bar={ /* a */ foo /* b */ } baz={ { a: 1 } } />;

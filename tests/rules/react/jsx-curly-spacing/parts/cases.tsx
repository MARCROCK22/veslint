declare const App: any;
declare const foo: any;
export const a = <App foo={foo}>{ foo }{
  foo}</App>;
export const b = <App foo={{ a: 1 }}><>{ foo}</></App>;

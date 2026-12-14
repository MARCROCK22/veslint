declare const App: any;
declare const foo: string;
export const a = <App>{foo}{
  foo
}</App>;
export const b = <App>{foo &&
  foo}</App>;

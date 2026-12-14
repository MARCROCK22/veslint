declare const App: any;
export const a = <App foo/>;
export const b = <App
  foo />;
export const c = <App
  foo>a</App>;
export const d = <App foo >a</App >;
export const e = <
  App />;
export const f = < App />;

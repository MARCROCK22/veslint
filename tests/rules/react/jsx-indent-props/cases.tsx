declare const App: any;
export const a = (
  <App
      foo
    bar
  />
);
export const b = <App foo
  bar />;
export const c = true
  ? <App
    foo
  />
  : <App
      bar />;

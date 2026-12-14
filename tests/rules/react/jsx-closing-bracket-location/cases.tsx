declare const App: any;
export const a = <App foo
/>;
export const b = <App
  foo />;
export const c = <App
  foo
  />;
export const d = <App
  foo
/>;
export const e = (
  <App
    foo={function () {
      return 1;
    }} bar>
    text
  </App>
);
export const f = <App
/>;
export const g = <App
  foo
  bar
    >
  text
</App>;

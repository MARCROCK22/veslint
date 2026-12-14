declare const App: any;
export const a = <App foo="bar" bar='a "b" c' baz="a\b">text</App>;
export const b = (
  <App foo="a
b">
    one &nbsp; two
    <b>three &amp;</b>
    &nbsp;
    four "five"
  </App>
);
export const c = <App>{' '}</App>;
export const d = <App foo={'a'}>{'a'} b</App>;

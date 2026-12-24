declare const App: any;
export const a = <App foo
  bar />;
export const b = <App
  foo bar />;
export const c = <App foo={{
}} />;
export const d = <App foo={{
}} bar />;
export const e = <App foo="a" bar="b" />;
export const fp1 = <App<string> foo
  bar />;
export const fp2 = <App<string> foo />;
export const fp3 = <App // comment
  foo bar />;
export const fp4 = <App /* comment */ foo
  bar />;
export const fp5 = <App
  {...{}} />;
export const fp6 = <a.b.c foo="𝒜" {...{
  a: 1 }} />;
export const fp7 = <a:b
  xlink:href="x"
></a:b>;
export const fp8 = <App>
  <App foo bar /></App>;

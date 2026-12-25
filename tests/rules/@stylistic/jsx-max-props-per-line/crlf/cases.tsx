declare const App: any;
export const a = <App foo />;
export const b = <App foo bar baz />;
export const c = <App
  foo bar={{
  }} baz
  {...{}} qux
/>;
export const mp1 = <App a b c d e />;
export const mp2 = <App a b
  c d e
  f {...{ a: 1, ...{} }} g />;
export const mp3 = <App a={{
  x: 1,
}} b c={() => {
  return <App d e f />;
}} g h />;
export const mp4 = <App xlink:href="x" xml:lang="en" {...( 1 as any )} />;
export const mp5 = <App a /* one */ b /* two */ c // three
  d	e   f />;
export const mp6 = <App<string> é="𝒜" b="é" c />;
export const mp7 = <App
  a b c>text</App>;

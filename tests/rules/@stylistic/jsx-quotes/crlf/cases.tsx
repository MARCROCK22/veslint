declare const App: any;
export const a = <App a="x" b='x' c={'x'} d={"x"} e={`x`} />;
export const b = <App a='it"s' b="it's" c='say "x"' d="a &quot; b" e='a &quot; b' f='a &apos; b' g="a &#39; b" />;
export const c = <App a='multi
  line' b="multi
  line" xml:lang='en' xlink:href="x" é='𝒜' f='' g="" />;
export const d = <App a = 'x' b=/* c */'y'><App a='x'>'text' "text"</App></App>;
export const e = <App<'x'> {...{ 'a': 'x', "b": "y" }} a=<App b='x' /> />;

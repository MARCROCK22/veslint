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
export const d = <App<string>
  foo // comment
      bar={() => {
    return <App
  x
        y />;
  }}
    /* comment */ baz
	qux
/>;
	export const e = <App
		foo
	  bar
			baz />;
export const f = [true
  ? <App
      foo
        bar
    />
  : false
    ? <App
  foo
      /> : <App
        é="𝒜"
          {...{}} />];
export const g = '𝒜' && <App foo={{
  a: 1 }}
  bar
       baz
    />;
export const h = <>
  {true ?
    <App
      foo
          bar /> :
    <a:b
      xlink:href="x"
        c />}
  <App
      foo
  />
</>;

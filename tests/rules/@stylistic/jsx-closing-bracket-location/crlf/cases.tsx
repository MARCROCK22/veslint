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
export const h = <App
  foo // the last one
  />;
export const i = <App // no props
  />;
export const j = <App
  foo /* a */ /* b */
    >text</App>;
export const k = [<App
  {...{ a: 1 }}
  title="𝒜"/>, <App
    foo="𝒜" bar
  />];
export const l = <App<string>
  foo
    />;
export const m = <App<string>
/>;
	export const n = <App
		foo
	/>;
	export const o = <App
		foo
        />;
export const p = <a:b
  xlink:href="x" /* c */
     />;
export const q = <App foo={{
  a: 1,
}} bar
/>;
export const r = <App
  foo
  bar={() => {
    return 1;
  }}
    ></App>;
export const s = <App
  foo / // c
  >;
export const t = <App
  foo
    / /* a */ /* b */ >;
export const u = <App
  / /* c */ >;

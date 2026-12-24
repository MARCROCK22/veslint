declare const App: any;
declare const foo: any;
export const a = <App>
  text
</App>;
export const b = (<App>
  text
</App>);
export const c = <App />;
let d;
d = <App>
  text
</App>;
export function E() {
  return <App>
    text
  </App>;
}
export const f = () => <App>
  text
</App>;
export const g = foo && <App>
  text
</App>;
export const h = foo ? <App>
  text
</App> : <b />;
declare const Wm: any;
declare let wm: any;
export const wm1 = {
  a: <Wm
    a />,
  b: (<Wm
    a />),
  c: <>
    a
  </>,
  d:
    <Wm
      a />,
  [<Wm
  />]: 1,
};
export const wm2 =
  // comment 𝒜
  <Wm
    a
  />;
export const wm3 =
  /* comment */ <Wm
    a
  />
export const wm4 = () =>
  <Wm
    a
  />;
export const wm5 = () => {
  wm ??= <Wm
    a
  />;
  wm =
	<Wm
		a
	/>
  return <Wm
    a
  /> };
export const wm6 = wm ? <Wm
  a
/> : (
  <Wm
    a
  />
);
export const wm7 = wm
  ? 1
  : <Wm
      a
    />;
export const wm8 = <Wm a={<Wm
  b
/>} b={
  <Wm
    c
  />
} c=<Wm
  d
/> d={(<Wm
  e
/>)}>{<Wm
  f
/>}{wm && <Wm
  g
/>}{wm ||
  <Wm
    h
  />}{wm ?? (<Wm
    i
  />
  )}</Wm>;
export const wm9 = <Wm
  a
/> as any;
export const wm10 = ((<Wm
  a
/>));
export const wm11 = function (a = <Wm
  b
/>) {
  wm.x = wm ? <Wm
    c
  /> : 2;
  wm = [<Wm
    d
  />];
  return (<>
    e
  </>
  );
};
export const wm12 = <Wm /> , wm13 = wm ? (wm ? <Wm
  a
/> : 1) : 2;
export const { wm14 = <Wm
  a
/> } = wm;

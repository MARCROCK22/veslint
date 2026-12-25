declare const App: any;
declare function render(...args: any[]): any;
declare class Root { constructor(...args: any[]); }
export const a = render(<App />);
export const b = render(<App
  foo />);
export const c = render(
  <App
    foo />
);
export const d = render(<App
  foo />, 1, <App
  bar
/>);
export const e = render(<App
  foo
/>
);
export const f = render(
  <App
    foo
  />, 1);
export const g = new Root(<App>
  text
</App>);
export const h = new Root(<></>, <>
  text 𝒜
</>);
export const i = render(1, /* before */ <App
  foo
/> /* after */);
export const j = render(<App
  foo
/>,);
export const k = render(<App
  foo
/>
  , 2);
export const l = render((<App
  foo
/>));
export const m = render<string>(<App
  foo
/>)?.(<App />)(<App
/>);
export const n = render(...[<App
/>], <App
/> as any, [<App
/>]);
export const o = render(1,
  <App /> , 3);
export const p = render(// comment
  <App
    foo
  /> // comment
);
export const q = new Root;

declare const App: any;
export const a = <div>text</div>;
export const b = <div><b>one</b> two {3}</div>;
export const c = (
  <div>
    <b /><i />
    text <App /> more
    {1} {2}
    <App.Item /> text
    <a:b />
  </div>
);
export const d = <div>
  text</div>;
export const e = <> {1}</>;
export const f = <App>a {1} b {2} c </App>;
export const g = <App> {1}{' '}{2} </App>;
export const h = <App>
  a {1} b
  c {2}
  {3} d &nbsp; <App /> 𝒜 <a:b /> e
</App>;
export const i = <App
  foo
>{1}
  {2}</App>;
export const j = <App>
  <App /> </App>;
export const k = <App>{/* comment */} <App
    foo
  /> text
</App>;
export const l = <App>
  {1} text {2}
</App>;
export const m = <App>{1} text {2}
</App>;
export const n = <App>
  {1} text {2}</App>;
export const o = <App>{1}</App>;
export const p = <App><a.b.c /></App>;
export const q = <App><></></App>;
export const r = <App><>
  a</></App>;
export const s = <App> {1} </App>;
export const t = <App>

  text

  {1}  {2}   text   {3}

</App>;
export const u = <App>text
  {1}
text</App>;
export const v = <App>	text	{1}	</App>;
export const w = <App><App>text</App> <App>{'x'} y</App></App>;
export const x = <App>
  text</App>;
export const y = <App>{
  1
} text {
  2
}</App>;
export const z = <App>The params are {1}</App>;
export const z2 = <App>
The params are
{' '}{1}</App>;
export const z3 = <App>before <b /> after</App>;
export const z4 = <App>
before
{' '}<b />
{' '}
after
</App>;

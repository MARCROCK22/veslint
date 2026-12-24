declare const App: any;
export const a = <App></App>;
export const b = <div></div>;
export const c = <App> </App>;
export const d = <App>
</App>;
export const e = <App.Item foo="a"></App.Item>;
export const f = <App>{' '}</App>;
export const g = <img></img>;
declare const Sc: any;
export const sc1 = <Sc></Sc>;
export const sc2 = <Sc> </Sc>;
export const sc3 = <Sc>
</Sc>;
export const sc4 = <Sc>&nbsp;
</Sc>;
export const sc5 = <Sc> 
</Sc>;
export const sc6 = <Sc>{' '}</Sc>;
export const sc7 = <Sc>{/* comment */}</Sc>;
export const sc8 = <Sc a b="𝒜" ></Sc>;
export const sc9 = <Sc<string> /* comment */></Sc>;
export const sc10 = <a.b.c>

	</a.b.c>;
export const sc11 = <a:b></a:b>;
export const sc12 = <A:b></A:b>;
export const sc13 = <div></div>;
export const sc14 = <div
  id="x"
></div>;
export const sc15 = <></>;
export const sc16 = <él></él>;
export const sc17 = <Sc>&#10;</Sc>;
export const sc18 = <my-element></my-element>;
export const sc19 = <this.x></this.x>;

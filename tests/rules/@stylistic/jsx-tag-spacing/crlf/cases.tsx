declare const App: any;
export const a = <App/>;
export const b = <App foo / >;
export const c = < App></ App>;
export const d = <App></App>;
export const e = <App foo
/>;
declare const Ts: any;
export const ts1 = <Ts/>;
export const ts2 = <Ts   />;
export const ts3 = <Ts / >;
export const ts4 = < Ts></ Ts>;
export const ts5 = <Ts ></Ts >;
export const ts7 = <
  Ts a
/>;
export const ts8 = <Ts
  a/>;
export const ts9 = <Ts
  a={1}>
</Ts
>;
export const ts10 = <Ts a /* c */ />;
export const ts11 = <Ts a/* c *//>;
export const ts12 = <Ts a // c
/>;
export const ts13 = <Ts<string>/>;
export const ts14 = <Ts<string> ></Ts>;
export const ts15 = <Ts<string> a={'𝒜'}/>;
export const ts16 = <a:b xlink:href="x"/>;
export const ts17 = <a.b.c {...{}} ></a.b.c>;
export const ts18 = < /* c */ Ts />;
export const ts19 = <></>;
export const ts20 = < ></ >;
export const ts21 = <Ts
  a={{
    b: 1,
  }}
  c />;
export const ts22 = <Ts a
  / >;
export const ts23 = <Ts
  a
>text</Ts>;
export const ts24 = <Ts a="x	"	/>;
export const ts25 = <Ts a / /* c */ >;
export const ts26 = <Ts a/ // c
  >;

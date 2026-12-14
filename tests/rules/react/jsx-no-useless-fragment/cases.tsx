import React, { Fragment } from 'react';

declare const App: any;
declare const items: any[];
export const a = <></>;
export const b = <>text</>;
export const c = <><App /></>;
export const d = <>{items}</>;
export const e = <>{items.map(() => 1)}</>;
export const f = <p><>text</></p>;
export const g = <App><>text</></App>;
export const h = <App>a<><b /><i /></></App>;
export const i = <Fragment key="a"><App /></Fragment>;
export const j = <React.Fragment><App /></React.Fragment>;
export const k = (
  <div>
    <>
      <App />
      <App />
    </>
  </div>
);
export const l = <><><App /></></>;
export const m = <App foo={<>text</>} />;
export const n = <Fragment />;
export const o = <p>a <>{' b '}</> c</p>;

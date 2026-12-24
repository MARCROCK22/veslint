import React, { Fragment } from 'react';
declare const Other: any;
export const a = <Fragment>text</Fragment>;
export const b = <React.Fragment><Fragment /></React.Fragment>;
export const c = <Fragment key="x">text</Fragment>;
export const d = <Fragment {...{}}>text</Fragment>;
export const e = <></>;
export const f = <Fragment
>
  <Fragment>𝒜</Fragment>
  <React.Fragment>
    {1}
  </React.Fragment>
</Fragment>;
export const g = <Other.Fragment></Other.Fragment>;
export const h = <React.Fragment.x></React.Fragment.x>;
export const i = <Fragment /* comment */></Fragment>;
export const j = <Fragment<string>></Fragment>;
export const k = <React:Fragment></React:Fragment>;
export const l = <fragment></fragment>;
export const m = < Fragment >text</ Fragment >;

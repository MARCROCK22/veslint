import React, { Fragment, Fragment as F, createElement } from 'react';

const { Fragment: G } = React;
const H = React.Fragment;
const K = F;
export const a = <React.Fragment><b /></React.Fragment>;
export const b = <Fragment>a <b /></Fragment>;
export const c = <F />;
export const d = <React.Fragment key="a"><b /></React.Fragment>;
export const e = <><b /></>;
export const f = <G><b /></G>;
export const g = <H></H>;
export const h = <K></K>;
export const i = createElement(Fragment);

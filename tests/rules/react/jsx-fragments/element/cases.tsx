import React, { Fragment } from 'react';

export const a = <React.Fragment><b /></React.Fragment>;
export const b = <Fragment><b /></Fragment>;
export const c = <><b /> a {1}</>;
export const d = <></>;

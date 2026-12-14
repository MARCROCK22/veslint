import React, { forwardRef } from 'react';

declare const x: any;
// Reported, with suggestions.
export const A = forwardRef((props) => <div {...props} />);
export const B = React.forwardRef(props => <div {...(props as any)} />);
export const C = React.forwardRef(function C(props) { return <div {...props} />; });
export const D = forwardRef(({ a }: any,) => <div>{a}</div>);
export const E = forwardRef<HTMLDivElement, any>((...props) => <div>{props}</div>);
// Not reported.
export const F = forwardRef((props, ref: any) => <div ref={ref} {...props} />);
export const G = forwardRef(() => <div />);
export const H = React.memo((props) => <div {...props} />);
export const I = x['forwardRef']((props: any) => <div {...props} />);

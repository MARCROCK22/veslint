import React from 'react';

const html = { __html: '' };
const props = { dangerouslySetInnerHTML: html };
const more = { ...props, children: 'a' };
export const a = <div dangerouslySetInnerHTML={html}>a</div>;
export const b = <div dangerouslySetInnerHTML={html} children="a" />;
export const c = <div {...props}>a</div>;
export const d = <div {...more} />;
export const e = <div dangerouslySetInnerHTML={html}>
</div>;
export const f = React.createElement('div', { dangerouslySetInnerHTML: html }, 'a');
export const g = React.createElement('div', { dangerouslySetInnerHTML: html, children: 'a' });
export const h = React.createElement('div', props, 'a');
export const i = React.createElement('div', { dangerouslySetInnerHTML: html });
export const j = <div dangerouslySetInnerHTML={html}>{undefined}</div>;

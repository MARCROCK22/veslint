import React from 'react';

const value = 'allow-scripts';
export const a = <iframe />;
export const b = <iframe sandbox="" />;
export const c = <iframe sandbox="allow-scripts allow-forms" />;
export const d = <iframe sandbox="allow-everything" />;
export const e = <iframe sandbox="allow-scripts allow-same-origin" />;
export const f = <iframe sandbox="allow-scripts  foo bar" />;
export const g = <iframe sandbox={value} />;
export const h = <iframe sandbox={'nope'} />;
export const i = <div sandbox="nope" />;
export const j = React.createElement('iframe');
export const k = React.createElement('iframe', { sandbox: 'allow-scripts allow-same-origin' });
export const l = React.createElement('iframe', { src: 'a' });
export const m = React.createElement('iframe', { sandbox: 'nope allow-forms' });

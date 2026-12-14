import React from 'react';

declare const App: any;
const text = 'a';
const object = { a: 1 };
const more = object;
export const a = <div style="color: red" />;
export const b = <App style={true} />;
export const c = <App style={text} />;
export const d = <App style={object} />;
export const e = <App style={more} />;
export const f = <App style={null} />;
export const g = <App style={{ color: 'red' }} />;
export const h = React.createElement('div', { style: 'a' });
export const i = React.createElement('div', { style: text });
export const j = React.createElement('div', { style: object });

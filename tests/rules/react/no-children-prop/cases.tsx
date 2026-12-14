import React from 'react';

declare const App: any;
declare const value: any;
export const a = <App children="a" />;
export const b = <App children={value}>a</App>;
export const c = <App>{value}</App>;
export const d = React.createElement('div', { children: 'a' });
export const e = React.createElement('div', {}, 'a');
export const f = React.createElement('div', value, value);
export const g = <App children={() => 1} />;

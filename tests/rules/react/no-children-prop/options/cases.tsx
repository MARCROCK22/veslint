import React from 'react';

declare const App: any;
export const a = <App children={() => 1} />;
export const b = <App>{() => 1}</App>;
export const c = <App>{function () {}}</App>;
export const d = <App children={1} />;
export const e = React.createElement(App, { children: () => 1 });
export const f = React.createElement(App, {}, () => 1);
export const g = <App>{() => 1} a</App>;

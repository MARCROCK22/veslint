import React from 'react';

declare const App: any;
export const a = <App style="a" />;
export const b = <div style="a" />;
export const c = React.createElement(App, { style: 'a' });

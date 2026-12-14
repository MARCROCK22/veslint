import React from 'react';

declare const App: any;
export const a = <a:b />;
export const b = <App.Item />;
export const c = <svg xlink:href="a" />;
export const d = React.createElement('a:b');
export const e = React.createElement('a.b', null);
export const f = React.createElement('a', null, 'b:c');

import React from 'react';

export const a = <div><a /><a /></div>;
export const b = <div><a /> <a /></div>;
export const c = <div><div /><div /></div>;
export const d = <div><b>a</b><i>b</i></div>;
export const e = React.createElement('div', undefined, [React.createElement('a'), React.createElement('span')]);
export const f = React.createElement('div', undefined, [React.createElement('a'), ' ', React.createElement('span')]);
export const g = (
  <div>
    <a />
    <a />
  </div>
);

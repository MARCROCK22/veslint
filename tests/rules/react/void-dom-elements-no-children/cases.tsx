import React from 'react';

export const a = <br>a</br>;
export const b = <img children="a" />;
export const c = <img dangerouslySetInnerHTML={{ __html: '' }} />;
export const d = <div>a</div>;
export const e = React.createElement('br', {}, 'a');
export const f = React.createElement('br', { children: 'a' });
export const g = React.createElement('img', { dangerouslySetInnerHTML: {} });
export const h = React.createElement('img', null, 'a');
export const i = <br></br>;

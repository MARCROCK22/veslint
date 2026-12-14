import React, { cloneElement } from 'react';

declare const App: any;
declare const items: any[];
export const a = items.map((item, i) => <App key={i} />);
export const b = items.map((item, i) => <App key={`a-${i}-${i}`} />);
export const c = items.map((item, i) => <App key={'a' + i} />);
export const d = items.map((item, i) => <App key={i.toString()} />);
export const e = items.map((item, i) => <App key={String(i)} />);
export const f = items.map((item, i) => <App key={item.id} index={i} />);
export const g = items.reduce((all, item, i) => all.concat(<App key={i} />), []);
export const h = items.map((item, i) => React.createElement('a', { key: i }));
export const i = items.flatMap((item, i) => cloneElement(item, { key: i, ...item }));
export const j = React.Children.map(items, (item, i) => <App key={i} />);
export const k = items?.map((item, i) => <App key={i} />);
export const l = items.map((item, [i]) => <App key={i} />);
export const m = items.map(() => items.map((item, i) => <App key={i} />));
export const n = items.map(function (item, i) {
  return <App key={i + 1 + item.id}>{items.map((other) => <App key={other ? i : 1} />)}</App>;
});
export const o = <App key="i" />;

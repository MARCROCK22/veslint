import { App } from 'app';

declare const ui: { Item: any };
export const a = <App />;
export const b = <Missing />;
export const c = <Missing.Item />;
export const d = <ui.Item />;
export const e = <lower.case />;
export const f = <div />;
export const g = <a:b />;
export function H(this: any) {
  return <this.App />;
}
export const i = <Array />;

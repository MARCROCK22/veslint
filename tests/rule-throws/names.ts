import { type } from 'node:os';

type();
export enum Level { a = 'high' }
export const settings = {
  url: 'a',
  inner: {
    port: 1,
    host: 2,
  },
};
export enum Name { b = 'b', a = 'a' }
export interface Second {
  b: string;
}
export interface First {
  a: string;
}
export { sep } from 'node:path';
export { EOL } from 'node:os';

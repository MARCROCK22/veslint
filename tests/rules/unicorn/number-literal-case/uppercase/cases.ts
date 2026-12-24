export const a = [0XFF, 0xff, 0xFf, 0xfF_aB, 0B11, 0b11, 0O17, 0o17];
export const b = [0XFFn, 0xffn, 0B11n, 0O17n, 12n, 0xaBcDeFn];
export const c = [1E3, 1e3, 1.5E-3, 1_0E+1_0, .5E1, 5.E1, 1.E1];
export const d = -0XaB;
export enum E { A = 0XaB, B = 1E3, C = 0xAB }
export type T = 0XaB | 1E3 | -0Xab | 0xabn;
export const obj = { 0XaB: 1, 1E3: 2, 0xab() {}, [0XaB]: 3 };
export class C { 0XaB = 1; m = 0Xab as number; n = (0xab)! satisfies number }
export const s = '0XaB 1E3';
export const t = `${0XaB} 0XaB`;
export const r = /0XaB/;
declare const é: number;
export const u = é + /* 0XaB */ 0XaB;

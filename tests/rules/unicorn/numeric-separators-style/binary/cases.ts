export const decimal = [1234, 12345, 123456, 1234567, 1_234_567, 12_34, 1_2345, 1_23, 1_234];
export const float = [12345.6789, 1234.56789, 12_345.67_89, 0.123456, 0.12_34, .123456, 1234567., 0.1_2];
export const exponent = [1e10, 1e12345, 12345e12345, 1E-12345, 1e+1_0, 12345.6789E1_2345, 1_0e1_0];
export const hexadecimal = [0xAB, 0xABCD, 0xAB_CD, 0xA_B_C, 0XABCDEF, 0xabc, 0x1, 0xA_BC];
export const binary = [0b1, 0b1010, 0b10101010, 0b1010_1010, 0b1_01, 0B10101, 0b10_1010];
export const octal = [0o1, 0o1234, 0o12345, 0o1234_5670, 0O12345670, 0o1_2];
export const bigint = [1234n, 12345n, 1_2345n, 0xABCDn, 0b10101n, 0o12345n, 0xAB_CDn];
export enum E { A = 12345, B = 0xABCD, C = 1_0 }
export type T = 12345 | -123456 | 0xABCDn;
export const obj = { 12345: 1, 0xABCD: 2, [123456]: 3 };
export const wrapped = [(12345), 12345 as number, <number>12345, 12345!, -12345, +1_2345];
export const text = ['12345', `12345 ${12345}`, /12345/];
declare const é: number;
export const u = é + 123456;

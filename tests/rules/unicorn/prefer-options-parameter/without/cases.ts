export function a(x?: string, y?: string) {}
export function b(x: string, y?: string, z = 'ñ') {}
export function c(x: string, y?: string) {}
export function d(x?: string, y?: string, options?: { a: string }) {}
export function e(x?: string, options?: { a: string }) {}
export function f(x?: string, ...rest: string[]) {}
export function g(x?: string, y?: string, ...rest: string[]) {}
export type Fn = (x?: string, y?: string) => void;

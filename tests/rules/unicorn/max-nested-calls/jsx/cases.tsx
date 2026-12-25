declare const a: any, b: any, c: any, d: any;
declare namespace JSX { interface IntrinsicElements { [name: string]: any } }
export {};

export const first = a(b(c(<p title={d(1)}>{d(1)}</p>)));
export const second = a(b(c(<>{d(a(b(c(1))))}</>)));
export const third = <p>{a(b(c(d(1))))}</p>;
export const fourth = <p {...a(b(c(d(1))))} />;

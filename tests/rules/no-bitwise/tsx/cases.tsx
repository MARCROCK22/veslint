declare const a: any;
export const x = <p title={a | 0} {...a & 1}>{~a}{a >> 1}</p>;

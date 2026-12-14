declare const text: string;
export const a1 = /\w/i;
export const a2 = /\w/im;
export const a3 = /\w/s;
export const a4 = text.split(/a/g);
export const a5 = text.split(/a/gy);
export const a6 = new RegExp(/a/g, 'i');

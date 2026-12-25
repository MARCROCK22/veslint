declare const flag: boolean;
declare const text: string;
eval('1');
export const kept = !!flag;
export const reported = [Boolean(flag), String(text), +1];

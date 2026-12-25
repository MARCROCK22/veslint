declare const flag: boolean;
export const all = [{ ...(flag ? { a: 1 } : {}) }, { ...(flag && { a: 1 }) }, { ...(!!flag && { a: 1 }) }];

declare const foo: string;
export const a = `é
${foo}` + 'b';
export const b = 'c' + `
${foo}`;
export const c = 'a' + 'b';

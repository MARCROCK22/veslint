export {};
function once(a: number) { return a; }
once(1);
const unused = (a: number) => a;
unused;
const arrow = (a?: number) => a; arrow();

type A = 1;

type B = 2;
interface C {}
function overloaded(value: string): void;
function overloaded(value: number): void;


function overloaded(value: unknown): void {}
export { overloaded };
export type { A, B, C };

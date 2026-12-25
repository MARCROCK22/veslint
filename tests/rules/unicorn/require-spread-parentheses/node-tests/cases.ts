declare const condition: boolean;
declare const first: string[], second: string[], third: string[];
declare function fn(...all: unknown[]): void;
fn(...condition ? [...first || second] : third);

declare const kind: string;
declare const other: string;
declare function use(...all: unknown[]): void;
use(kind === 'a' || kind === 'b');
use(kind !== 'a' && 'b' !== kind);
use(kind === 'a' || other === 'b');
use(kind === 'a');
use(kind === other || other === kind);

declare const kind: string;
declare const count: number;
declare const other: string;
declare const anything: any;
declare const union: 'a' | 'b' | 'c' | 'd';
declare const object: { kind: string; next?: { kind: string } };
declare function read(): string;
declare function use(...all: unknown[]): void;
function generic<T extends string, U extends 'a' | 'b'>(value: T, narrow: U) {
  use(value === 'a' || value === 'b' || value === 'c');
  use(narrow === 'a' || narrow === 'b' || narrow === ('c' as never));
}
class Foo {
  kind = '';
  test() {
    return this.kind === 'a' || this.kind === 'b' || this.kind === 'ñ 😀';
  }
}

use(kind === 'a' || kind === 'b' || kind === 'c');
use(kind !== 'a' && kind !== 'b' && kind !== 'c');
use('a' === kind || kind === 'b' || 'c' === kind);
use(kind === 'a' || (kind === 'b' || kind === 'c'));
use(kind == 'a' || kind == 'b' || kind == 'c');
use(count == 1 || count === 2 || count == 3);
use(object.kind === 'a' || object['kind'] === 'b' || object!.kind === 'c');
use(anything === 1 || anything === 'b' || anything === null);
use((kind as string) === 'a' || kind === other || kind === 'c');
use(kind === 'a' || kind === 'b' || kind === 'c' ? 1 : 2);
if (!(kind === 'a' || kind === 'b' || kind === 'c' || kind === 'd')) use(generic, Foo);

// Not reported.
use(kind === 'a' || kind === 'b');
use(kind === 'a' || kind === 'b' || other === 'c');
use(kind === 'a' || kind === 'b' || count > 1);
use(kind === 'a' && kind === 'b' && kind === 'c');
use(kind !== 'a' || kind !== 'b' || kind !== 'c');
use(union === 'a' || union === 'b' || union === 'c');
use(read() === 'a' || read() === 'b' || read() === 'c');
use(object.next?.kind === 'a' || object.next?.kind === 'b' || object.next?.kind === 'c');
use(anything == 1 || anything == 2 || anything == 3);
use(count == 1 || (count as unknown) == '2' || count == 3);
use(kind === undefined || other === undefined || object === undefined);
use(count === 1 || count === NaN || count === 3);
use(kind === kind || kind === 'b' || kind === 'c');
use(kind === 'a' ?? kind === 'b' ?? kind === 'c');

declare const array: { id: number }[];
declare function use(...values: unknown[]): void;

use(array.filter(item => item.id === 1)[0]);
use(array.filter(item => item.id === 1).shift());
use(array.filter(item => item.id === 1).at(0));
use(array.filter(item => item.id === 1).pop());
use(array.filter(item => item.id === 1).at(-1));
use(array.filter(item => item.id === 1).slice(-1)[0]);
use(array.filter(item => item.id === 1).slice(-1).pop());
use(array.filter(item => item.id === 1).slice(-1).shift());

declare const array: number[];
declare const nested: { ñ: { list: string[] } };
declare const text: string;
declare const maybe: number[] | undefined;
declare const nodes: NodeListOf<HTMLElement>;
declare const collection: HTMLCollection | null;
declare const index: number;
declare const _: { last(value: unknown): unknown };
declare const lodash: typeof _;
declare const underscore: typeof _;
declare const constructors: (new () => unknown)[];
declare function use(...values: unknown[]): void;

// Index access.
use(array[array.length - 1]);
use(array[array.length-1]);
use(array[array.length -  1]);
use(array[array.length -/* keep */1]);
use(array[array/* keep */.length - 1]);
use(array[(array.length) - 1]);
use(array[(array.length - 1)]);
use(array[array.length - 1 - 2]);
use(array[array.length - 0x1]);
use(array[array.length - 1.5]);
use(array[array.length - 0]);
use(array[array.length + 1]);
use(array[array.length - 9007199254740993]);
use(array[array.length - index]);
use(array[(array.length as number) - 1]);
use(array[array!.length - 1]);
use(array![array!.length - 1]);
use((array)[array.length - 1]);
use(array[array.length - 1]!.toFixed());
use(nested.ñ.list[nested.ñ.list.length - 1]);
use(nested['ñ'].list[nested.ñ['list'].length - 1], '😀');
use(maybe?.[maybe.length - 1]);
use(maybe![maybe!.length - 1]);
use(text[text.length - 1]);
use(array[index]);
use(array[0]);
use(nodes[nodes.length - 1]);
use(collection![collection!.length - 1]);
use(document.querySelectorAll('a')[document.querySelectorAll('a').length - 1]);
use(document.body.children[document.body.children.length - 1]);
array[array.length - 1] = 1;
array[array.length - 1]!++;
delete array[array.length - 1];
[array[array.length - 1]] = [1];
(array[array.length - 1] as number) = 1;
(constructors as unknown as (() => void)[])[constructors.length - 1]!();
(array as unknown as (() => void)[])[array.length - 1]!();
constructors[constructors.length - 1]!();
constructors[constructors.length - 1]`a`;
new constructors[constructors.length - 1]();
new constructors[constructors.length - 1]!();
new (constructors[constructors.length - 1]!)();
new (class { a = [Date]; }.prototype.a[0]!)();
function arguments_() {
  return arguments[arguments.length - 1];
}

// `charAt`
use(text.charAt(text.length - 1));
use(text.charAt((text.length) - 2));
use(text?.charAt(text.length - 1));
use(text.charAt(text/* keep */.length - 1));
use(text.charAt(0));
use(text.charAt(index));
use(text['charAt'](text.length - 1));
use(text.charAt?.(text.length - 1));

// `substring`
use(text.substring(0, 1));
use(text.substring(1, 0));
use(text.substring(index, index + 1));
use(text.substring(index, 1 + index));
use(text.substring(index + 1, index));
use(text.substring(index - 1, index));
use(text.substring((index), (index) + 1));
use(text.substring((index, 1), (index, 1) + 1));
use(text.substring(index /* keep */, index + 1));
use(text.substring(/* keep */ index, index + 1));
use(text.substring(0, 2));
use(text.substring(index, index + 2));
use(text.substring(index, index - 1));
use(text?.substring(0, 1));
use(text.substring(nested.ñ.list.length, nested.ñ.list.length + 1));

// `slice`
use(array.slice(-1)[0]);
use(array.slice(-1).pop());
use(array.slice(-1).shift());
use(array.slice(-2)[0]);
use(array.slice(-2).pop());
use(array.slice(-2, -1)[0]);
use(array.slice(-2, -1).pop());
use(array.slice((-2), (-1))[0]);
use(array.slice(-2, -1, )[0]);
use(array.slice(-1, 0)[0]);
use(array.slice(-1, index)[0]);
use(array.slice(-3, -1)[0]);
use(array.slice(-1)[0x0]);
use(array.slice(-1)[1]);
use(array.slice(-1)?.[0]);
use(array.slice(-1)!.pop());
use((array.slice(-1))[0]);
use(maybe?.slice(-1)[0]);
use(array.slice(-1/* keep */)[0]);
use(array.slice(-1)[/* keep */0]);
use(array/* keep */.slice(-1)[0]);
use(array.slice(-1.5)[0]);
use(Array.prototype.slice.call(array, -1)[0]);
array.slice(-1)[0] = 1;
array.slice(-1)[0]!();
use(document.querySelectorAll('a').slice(-1)[0]);

// Functions that give the last element.
use(_.last(array));
use(lodash.last((array)));
use(underscore.last(maybe ?? array));
use(_.last(/* keep */ array));
use(_.last([1, 2]));
use(_.last(array, 1));
use(_.last(...array));
use(_?.last(array));
use(_.last?.(array));
use(_['last'](array));
use(_.last(nodes));
use(_.last(new Array(1)));
use(_.last(new Array));
use(typeof _.last(array));
const before = 1
_.last([1])
function returned() { return _.last(array) }
function lastArgument() { return _.last(arguments); }
use(before, returned, lastArgument, arguments_);

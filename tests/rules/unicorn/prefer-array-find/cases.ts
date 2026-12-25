declare const array: { id: number; ñ: string }[];
declare const maybe: { id: number }[] | undefined;
declare const set: Set<number>;
declare const stream: { filter(callback: (value: number) => boolean): number[] };
declare function isGood(value: unknown): boolean;
declare function use(...values: unknown[]): void;

// Fixed: the callback has no side effects.
use(array.filter(item => item.id === 1)[0]);
use(array.filter(item => item.ñ === '😀')[0]);
use(array.filter(item => item.id === 1).shift());
use(array.filter(item => item.id === 1).at(0));
use(array.filter(item => item.id === 1).pop());
use(array.filter(item => item.id === 1).at(-1));
use(array.filter(item => item.id === 1).slice(-1)[0]);
use(array.filter(item => item.id === 1).slice(-1).pop());
use(array.filter(item => item.id === 1).slice(-1).shift());
use(maybe?.filter(item => item.id === 1)[0]);
use(maybe?.filter(item => item.id === 1).shift());
use(maybe!.filter(item => item.id === 1)!.shift());
use((array.filter(item => item.id === 1))[0]);
use((array.filter(item => item.id === 1)).pop());

// Suggested: the callback may have side effects.
use(array.filter(isGood)[0]);
use(array.filter(item => isGood(item)).shift());
use(array.filter(function (item) { return isGood(item); }, array).at(-1));
use(array.filter(isGood).slice(-1)[0]);
use(array.filter(isGood).slice(-1).pop());

// Comments.
use(array.filter(item => item.id === 1)/* keep */[0]);
use(array.filter(item => item.id === 1)[/* keep */ 0]);
use(array.filter(item => item.id === 1).shift(/* keep */));
use(array.filter(item => item.id === 1).slice(-1 /* keep */)[0]);
use(array.filter(item => item.id === 1).slice(-1).pop(/* keep */));
use(array.filter(item => /* keep */ item.id === 1)[0]);

// A write or a reference to the element.
array.filter(item => item.id === 1)[0] = array[0]!;
delete array.filter(item => item.id === 1)[0];
(array.filter(item => item.id === 1)[0] as unknown) = 1;
array.filter(item => item.id === 1)[0]!.id++;
(array.filter(item => item.id === 1) as unknown as (() => void)[])[0]!();
array.filter(item => item.id === 1)[0]!();

{
  const [first] = array.filter(item => item.id === 1);
  const[touching]=array.filter(item => item.id === 1);
  const [{ id }] = array.filter(item => item.id === 1);
  const [{ ñ } = { ñ: 'a' }] = array.filter(item => item.id === 1);
  const [withDefault = array[0]] = array.filter(item => item.id === 1);
  const [typed]: { id: number }[] = array.filter(item => item.id === 1);
  const [/* keep */ commented] = array.filter(item => item.id === 1);
  const [suggested] = array.filter(isGood);
  const [...rest] = array.filter(item => item.id === 1);
  const [, second] = array.filter(item => item.id === 1);
  const [one, two] = array.filter(item => item.id === 1);
  const [] = array.filter(item => item.id === 1);
  use(first, touching, id, ñ, withDefault, typed, commented, suggested, rest, second, one, two);
}

{
  let first: { id: number } | undefined;
  let id = 0;
  let other;
  [first] = array.filter(item => item.id === 1);
  [{ id }] = array.filter(item => item.id === 1) as [{ id: number }];
  [{ id }] = array.filter(item => item.id === 1);
  ([{ id }] = array.filter(item => item.id === 1));
  [first = array[0]] = array.filter(item => item.id === 1);
  [first] = array.filter(isGood);
  other = [first] = array.filter(item => item.id === 1);
  use([first] = array.filter(item => item.id === 1));
  for ([first] = array.filter(item => item.id === 1); id < 1; [first] = array.filter(item => item.id === 2)) use(first);
  for (; [first] = array.filter(item => item.id === 1); ) use(first);
  ([first] = array.filter(item => item.id === 1)), use(other);
}

{
  const items = array.filter(item => item.id === 1);
  use(items[0], items[0]!.id);
}
{
  const items = array.filter(item => item.id === 1);
  const item = 1;
  use(items[0], item);
}
{
  const news = array.filter(isGood);
  const [first] = news;
  let second;
  [second] = news;
  use(first, second);
}
{
  let foo = array.filter(item => item.id === 1);
  use(foo[/* keep */ 0]);
}
{
  const classes = array.filter(item => item.id === 1);
  const [{ id }] = classes;
  let ñ;
  [{ ñ }] = classes;
  use(id, ñ);
}
{
  const items = array.filter(item => item.id === 1);
  const [first = array[0]] = items;
  use(first);
}
{
  const items = array.filter(item => item.id === 1);
  use({ items: items[0] }, `${items[0]}`);
}
{
  const typed: { id: number }[] = array.filter(item => item.id === 1);
  use(typed[0]);
}
{
  const written = array.filter(item => item.id === 1);
  written[0] = array[0]!;
}
{
  const both = array.filter(item => item.id === 1);
  use(both[0], both.length);
}
{
  const unused = array.filter(item => item.id === 1);
}
{
  const optional = array.filter(item => item.id === 1);
  use(optional?.[0], (optional[0] as unknown));
}
export const exported = array.filter(item => item.id === 1);
use(exported[0]);

// Not arrays, other arguments and other accesses.
use((set as unknown as Set<number> & { filter(callback: () => boolean): number[] }).filter(() => true)[0]);
use(stream.filter(value => value === 1)[0]);
use(array.filter(item => item.id === 1)[1]);
use(array.filter(item => item.id === 1)[0x0]);
use(array.filter(item => item.id === 1)[0.0]);
use(array.filter(item => item.id === 1).at(-1.0));
use(array.filter(item => item.id === 1).at(1));
use(array.filter(item => item.id === 1).slice(-2)[0]);
use(array.filter(item => item.id === 1)?.shift());
use(array.filter(item => item.id === 1)?.[0]);
use(array.filter?.(item => item.id === 1)[0]);
use(array.filter(item => item.id === 1, array)[0]);
use(array['filter'](item => item.id === 1)[0]);
use((array as unknown as { filter(): unknown[] }).filter()[0]);

declare function getArray(): Promise<number[]>;
declare function getObject(): Promise<{ foo: number; bar: number }>;

async function f() {
  // Fixed.
  const first = (await getArray())[0];
  const second = (await getArray())[1];
  const foo = (await getObject()).foo;
  const minus = (await getArray())[-0];
  // Reported, not fixed.
  const third = (await getArray())[2];
  const other = (await getObject()).bar;
  const typed: number = (await getArray())[0];
  const comment = (await getArray() /* c */)[0];
  const optional = (await getObject())?.foo;
  (await getObject()).foo = 1;
  const nested = { a: (await getObject()).foo };
  const object = (await ({ 0: 1 } as unknown as Promise<number[]>))[0];
  // Not reported.
  const value = await getObject();
  return [first, second, foo, minus, third, other, typed, comment, optional, nested, object, value];
}
export { f };

// 81.0.2: a string is read by code points when it is destructured, comments and `using` have no fix.
declare function getResources81(): Promise<{ resource: Disposable & AsyncDisposable }>;
declare const text81: Promise<string>, values81: Promise<number[]>, either81: Promise<string | number[]>;
export async function strings81() {
	const first = (await text81)[0];
	const second = (await values81)[1];
	const third = (await either81)[0];
	const astral = (await '\u{1F600}a')[0];
	const plain = (await 'ab')[1];
	const commented = (await /* keep */ values81)[0];
	return [first, second, third, astral, plain, commented];
}
export async function resources81() {
	using resource = (await getResources81()).resource;
	await using other = (await getResources81()).resource;
	const { resource: last } = await getResources81();
	return [resource, other, last];
}

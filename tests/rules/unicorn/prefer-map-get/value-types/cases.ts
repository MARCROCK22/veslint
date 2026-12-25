// The types of the values that `{}` and `{} | null` take: a plain lookup may keep null, the others not.
export {};
declare const key: string;
declare function use(...values: unknown[]): void;
enum Color { Red, Green = 'green' }

function values(
	nulls: Map<string, null>, undefineds: Map<string, undefined>, both: Map<string, null | undefined>,
	voids: Map<string, void>, nevers: Map<string, never>, anys: Map<string, any>, unknowns: Map<string, unknown>,
	nullable: Map<string, {} | null>, numbers: Map<string, 0 | null>, colors: Map<string, Color | null>,
	voidOrNull: Map<string, void | null>, objects: Map<string, object | null>,
) {
	if (nulls.has(key)) { const value = nulls.get(key); use(value); }
	if (nulls.has(key)) { const value = nulls.get(key)!; use(value); }
	if (undefineds.has(key)) { const value = undefineds.get(key); use(value); }
	if (both.has(key)) { const value = both.get(key); use(value); }
	if (voids.has(key)) { const value = voids.get(key); use(value); }
	if (nevers.has(key)) { const value = nevers.get(key); use(value); }
	if (anys.has(key)) { const value = anys.get(key); use(value); }
	if (unknowns.has(key)) { const value = unknowns.get(key); use(value); }
	if (nullable.has(key)) { const value = nullable.get(key); use(value); }
	if (nullable.has(key)) { const value = nullable.get(key)!; use(value); }
	if (numbers.has(key)) { const value = numbers.get(key); use(value); }
	if (colors.has(key)) { const value = colors.get(key); use(value); }
	if (voidOrNull.has(key)) { const value = voidOrNull.get(key); use(value); }
	if (objects.has(key)) { const value = objects.get(key); use(value); }
}

function generics<
	T, U extends unknown, N extends {} | null, E extends {}, M extends {} | undefined, L extends string | null, O extends object, K extends keyof O,
>(
	plain: Map<string, T>, unknown: Map<string, U>, nullable: Map<string, N>, empty: Map<string, E>, maybe: Map<string, M>,
	text: Map<string, L>, member: Map<string, O[K]>, keys: Map<string, K>, nonNullable: Map<string, NonNullable<T>>,
	nonNullableOrNull: Map<string, NonNullable<T> | null>, conditional: Map<string, T extends string ? 1 : null>,
	conditionalUndefined: Map<string, T extends string ? 1 : undefined>, partial: Map<string, Partial<O>[K]>,
	either: Map<string, E | N>, intersection: Map<string, T & {}>, intersectionOrNull: Map<string, (T & {}) | null>,
	intersectionNullable: Map<string, T & ({} | null)>, lists: Map<string, T[]>,
) {
	if (plain.has(key)) { const value = plain.get(key); use(value); }
	if (unknown.has(key)) { const value = unknown.get(key); use(value); }
	if (nullable.has(key)) { const value = nullable.get(key); use(value); }
	if (nullable.has(key)) { const value = nullable.get(key)!; use(value); }
	if (empty.has(key)) { const value = empty.get(key); use(value); }
	if (maybe.has(key)) { const value = maybe.get(key); use(value); }
	if (text.has(key)) { const value = text.get(key); use(value); }
	if (member.has(key)) { const value = member.get(key); use(value); }
	if (keys.has(key)) { const value = keys.get(key); use(value); }
	if (nonNullable.has(key)) { const value = nonNullable.get(key); use(value); }
	if (nonNullableOrNull.has(key)) { const value = nonNullableOrNull.get(key); use(value); }
	if (conditional.has(key)) { const value = conditional.get(key); use(value); }
	if (conditionalUndefined.has(key)) { const value = conditionalUndefined.get(key); use(value); }
	if (partial.has(key)) { const value = partial.get(key); use(value); }
	if (either.has(key)) { const value = either.get(key); use(value); }
	if (intersection.has(key)) { const value = intersection.get(key); use(value); }
	if (intersectionOrNull.has(key)) { const value = intersectionOrNull.get(key); use(value); }
	if (intersectionNullable.has(key)) { const value = intersectionNullable.get(key); use(value); }
	if (lists.has(key)) { const value = lists.get(key); use(value); }
}
void values;
void generics;

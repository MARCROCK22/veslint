// The union of the values of several maps (checker.getUnionType), and what it leaves out.
export {};
declare const key: string;
enum Color { Red = 1, Green }
interface Shape { kind: 'a' }

function maps<T, U extends string[], O extends object>(
	nevers: Map<string, never> | Map<string, string[]>, onlyNevers: Map<string, never> | ReadonlyMap<string, never>,
	literals: Map<string, 'a'> | Map<string, 'b'>, literalAndText: Map<string, ''> | Map<string, `a${string}`>,
	emptyText: Map<string, ''> | Map<string, string>, colors: Map<string, Color> | Map<string, Color.Red>,
	anys: Map<string, any> | Map<string, string[]>, unknowns: Map<string, unknown> | Map<string, string[]>,
	undefineds: Map<string, undefined> | Map<string, string[]>, nulls: Map<string, null> | Map<string, string[]>,
	voids: Map<string, void> | Map<string, undefined>, parameters: Map<string, T> | Map<string, string[]>,
	constrained: Map<string, U> | Map<string, string[]>, nonNullable: Map<string, NonNullable<T>> | Map<string, O>,
	shapes: Map<string, Shape[]> | ReadonlyMap<string, readonly Shape[]>, objects: Map<string, object> | Map<string, () => void>,
	booleans: Map<string, true> | Map<string, false>, weak: WeakMap<object, string[]> | WeakMap<object, [1]>,
	intersected: (Map<string, string[]> & { a: 1 }) | Map<string, [2]>,
	three: Map<string, never> | Map<string, string[]> | ReadonlyMap<string, [1]>,
) {
	if (nevers.get(key)) {}
	nevers.get(key) !== undefined;
	if (onlyNevers.get(key)) {}
	onlyNevers.get(key) !== undefined;
	if (literals.get(key)) {}
	literals.get(key) != null;
	if (literalAndText.get(key)) {}
	if (emptyText.get(key)) {}
	emptyText.get(key) !== undefined;
	if (colors.get(key)) {}
	colors.get(key) !== undefined;
	if (anys.get(key)) {}
	anys.get(key) !== undefined;
	unknowns.get(key) !== undefined;
	undefineds.get(key) !== undefined;
	nulls.get(key) !== undefined;
	nulls.get(key) != null;
	voids.get(key) !== undefined;
	parameters.get(key) !== undefined;
	constrained.get(key) !== undefined;
	if (constrained.get(key)) {}
	nonNullable.get(key) !== undefined;
	nonNullable.get(key) != null;
	if (shapes.get(key)) {}
	if (objects.get(key)) {}
	if (booleans.get(key)) {}
	booleans.get(key) !== undefined;
	if (weak.get(objects)) {}
	if (intersected.get(key)) {}
	intersected.get(key) !== undefined;
	if (three.get(key)) {}
}
void maps;

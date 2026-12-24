// unicorn/no-useless-spread with checkConditionalPushSpreads (81.0.2): an `if` instead of the spread.
declare const ready: boolean, override: boolean, first: number, second: number;
declare function getItems(): number[];
const items: number[] = [];
items.push(...(ready ? [first] : []));
void items.unshift(...(ready ? [] : [first]));
items.push(...(ready || override ? [] : [first, second]));
items['push'](...(ready ? [(first, second)] : []));
if (ready) items.push(...(override ? [first] : [])); else items.push(...(override ? [] : [second]));
items.push(/* keep */ ...(ready ? [first] : []));
switch (first) {
	case 1:
		items.push(...(ready ? [first] : []));
		break;
}
// Not reported.
items.push(...(ready ? getItems() : []));
items.push(...(ready ? [] : []));
items.push(...(ready ? [first] : [second]));
items.push(...(ready ? [...getItems()] : []));
items.push(first, ...(ready ? [second] : []));
const length = items.push(...(ready ? [first] : []));
items?.push(...(ready ? [first] : []));
export { items, length };

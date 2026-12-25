declare const a: boolean, b: boolean, c: boolean;
declare function f(...values: unknown[]): number;
function several(x: string | number) {
	if (a) {
		f('ñ😀');
		return 1;
	}

	if (b) {
		f('ñ😀');
		return 1;
	}
	f();
	if (a) {
		f(1);
		return 1;
	}
	if (b) {
		f(2);
		return 1;
	}
	f();
	if (a) {
		f(1);
		f(1);
		return 1;
	}
	if (b) {
		f(1);
		return 1;
	}
	f();
	if (typeof x === 'string') {
		f(x);
		return 1;
	}
	if (b) {
		f(x);
		return 1;
	}
	f();
	if (a) {
		const value = f(x);
		f(value);
		return value;
	}
	if (b) {
		const value = f(x);
		f(value);
		return value;
	}
	f();
	if (a) {
		String.raw`a`;
		return 1;
	}
	if (b) {
		String.raw`a`;
		return 1;
	}
	f();
	if (a) {
		// comment
		f(x);
		return;
	}
	if (b) {
		f(x);
		return;
	}
	f();
	if (a) {
		f({a: 1, b: x});
		process.exit(1);
	}
	if (b) {
		f({a: 1, b: x});
		process.exit(1);
	}
	f();
	if (a) {
		return 1;
	}
	if (c) return 1;
}
// The tests of the rule that call the linter themselves (typed).
function assigned(value: string | number) {
	if (typeof value === 'string') {
		value = 0;
		return value;
	}
	if (typeof value === 'number') {
		value = 0;
		return value;
	}
}
function assignedCompound(value: string | number) {
	if (typeof value === 'string') {
		value += 1;
		return;
	}
	if (typeof value === 'number') {
		value += 1;
		return;
	}
}
function calls(first: boolean, second: boolean) { if (first) { f(); return; } if (second) { f(); return; } }
function body0Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { f('cleanup'); f(index); return f(); }
		if (f('second', b)) { f('cleanup'); f(index); return f(); }
		f('body');
	}
	f('after');
}
function body0Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { f('cleanup'); f(index); throw f(); }
		if (f('second', b)) { f('cleanup'); f(index); throw f(); }
		f('body');
	}
	f('after');
}
function body0Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { f('cleanup'); f(index); break; }
		if (f('second', b)) { f('cleanup'); f(index); break; }
		f('body');
	}
	f('after');
}
function body0Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { f('cleanup'); f(index); continue; }
		if (f('second', b)) { f('cleanup'); f(index); continue; }
		f('body');
	}
	f('after');
}
function body1Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { const value = index * 2; f(value); return f(); }
		if (f('second', b)) { const value = index * 2; f(value); return f(); }
		f('body');
	}
	f('after');
}
function body1Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { const value = index * 2; f(value); throw f(); }
		if (f('second', b)) { const value = index * 2; f(value); throw f(); }
		f('body');
	}
	f('after');
}
function body1Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { const value = index * 2; f(value); break; }
		if (f('second', b)) { const value = index * 2; f(value); break; }
		f('body');
	}
	f('after');
}
function body1Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { const value = index * 2; f(value); continue; }
		if (f('second', b)) { const value = index * 2; f(value); continue; }
		f('body');
	}
	f('after');
}
function body2Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { var hoisted = index; f(hoisted); return f(); }
		if (f('second', b)) { var hoisted = index; f(hoisted); return f(); }
		f('body');
	}
	f('after');
}
function body2Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { var hoisted = index; f(hoisted); throw f(); }
		if (f('second', b)) { var hoisted = index; f(hoisted); throw f(); }
		f('body');
	}
	f('after');
}
function body2Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { var hoisted = index; f(hoisted); break; }
		if (f('second', b)) { var hoisted = index; f(hoisted); break; }
		f('body');
	}
	f('after');
}
function body2Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { var hoisted = index; f(hoisted); continue; }
		if (f('second', b)) { var hoisted = index; f(hoisted); continue; }
		f('body');
	}
	f('after');
}
function body3Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { function helper() { return index; } f(helper()); return f(); }
		if (f('second', b)) { function helper() { return index; } f(helper()); return f(); }
		f('body');
	}
	f('after');
}
function body3Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { function helper() { return index; } f(helper()); throw f(); }
		if (f('second', b)) { function helper() { return index; } f(helper()); throw f(); }
		f('body');
	}
	f('after');
}
function body3Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { function helper() { return index; } f(helper()); break; }
		if (f('second', b)) { function helper() { return index; } f(helper()); break; }
		f('body');
	}
	f('after');
}
function body3Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { function helper() { return index; } f(helper()); continue; }
		if (f('second', b)) { function helper() { return index; } f(helper()); continue; }
		f('body');
	}
	f('after');
}
function body4Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } return f(); }
		if (f('second', b)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } return f(); }
		f('body');
	}
	f('after');
}
function body4Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } throw f(); }
		if (f('second', b)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } throw f(); }
		f('body');
	}
	f('after');
}
function body4Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } break; }
		if (f('second', b)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } break; }
		f('body');
	}
	f('after');
}
function body4Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } continue; }
		if (f('second', b)) { for (const item of [1, 2, 3]) { if (item === 2) { break; } f(item); } continue; }
		f('body');
	}
	f('after');
}
function body5Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } return f(); }
		if (f('second', b)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } return f(); }
		f('body');
	}
	f('after');
}
function body5Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } throw f(); }
		if (f('second', b)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } throw f(); }
		f('body');
	}
	f('after');
}
function body5Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } break; }
		if (f('second', b)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } break; }
		f('body');
	}
	f('after');
}
function body5Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } continue; }
		if (f('second', b)) { try { throw index; } catch (error) { f('caught', error); } finally { f('finally'); } continue; }
		f('body');
	}
	f('after');
}
function body6Return() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { inner: { if (index === 0) { break inner; } f('inner'); } return f(); }
		if (f('second', b)) { inner: { if (index === 0) { break inner; } f('inner'); } return f(); }
		f('body');
	}
	f('after');
}
function body6Throw() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { inner: { if (index === 0) { break inner; } f('inner'); } throw f(); }
		if (f('second', b)) { inner: { if (index === 0) { break inner; } f('inner'); } throw f(); }
		f('body');
	}
	f('after');
}
function body6Break() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { inner: { if (index === 0) { break inner; } f('inner'); } break; }
		if (f('second', b)) { inner: { if (index === 0) { break inner; } f('inner'); } break; }
		f('body');
	}
	f('after');
}
function body6Continue() {
	for (let index = 0; index < 2; index++) {
		if (f('first', a)) { inner: { if (index === 0) { break inner; } f('inner'); } continue; }
		if (f('second', b)) { inner: { if (index === 0) { break inner; } f('inner'); } continue; }
		f('body');
	}
	f('after');
}

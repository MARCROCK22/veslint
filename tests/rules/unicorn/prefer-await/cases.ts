// unicorn/prefer-await

declare function load(): Promise<{ name: string }>;
declare function use(value: unknown): void;
declare const promise: Promise<number>;
declare const maybe: Promise<number> | undefined;
declare const anything: any;
declare const nothing: unknown;
declare const schema: { then(value: string): string; catch(value: string): string; finally(value: string): string };
declare const mixed: Promise<number> | { then(value: unknown): string };
declare const thenable: PromiseLike<number>;
declare const table: { load(): Promise<number>; ready: Promise<number> };

// a statement: the suggestion
load().then(value => use(value));
load().then(value => {
	use(value);
});
load().then((value) => { use(value); });
load().then(() => use(1));
load().then(() => {});
load().then(value => {
});
load().then(value => (
	use(value)
));
load().then(value =>
	use(value));
load().then(async value => {
	const result = await value;
	use(result);
});
table.load().then(value => use(value));
table.ready.then(value => ({ value }));
(promise).then(value => use(value));
(promise as Promise<any>).then(value => use(value));
anything.then(value => value.name);
thenable.then(value => use(value));
promise.then(value => { value = value + 1; use(value); });
promise.then(value => { value++; });
promise.then(value => ({ value } = { value: 2 }));

function inner() {
	load().then(value => use(value));
	load().then(value => {
		use(value);
		if (value) {
			use(1);
		}
	});
	if (anything)
		load().then(value => use(value));
	{
			load().then(value => use(value));
	}
	switch (1) {
		case 1:
			load().then(value => use(value));
	}
	return load().then(value => value);
}

class Loader {
  load() {
    load().then(value => use(this));
    load().then(value => {
        use(this);
    });
    load()
      .then(value => use(value));
    table
      .load()
      .then(value => {
        use(value);
      });
  }
}

// no suggestion
load().catch(error => use(error));
load().finally(() => use(1));
load().then(value => use(value), error => use(error));
load().then();
load().then(use);
load().then(function (value) { use(value); });
load().then(value => use(value)).catch(error => use(error));
load().then(({ name }) => use(name));
load().then((value: unknown) => use(value));
load().then((value): void => use(value));
load().then(<T>(value: T) => use(value));
load().then((value, other) => use(value));
load().then((value?) => use(value));
load().then((...values) => use(values));
load().then((value = { name: '' }) => use(value));
load()['then'](value => use(value));
maybe?.then(value => use(value));
anything?.load().then(value => use(value));
anything.then?.(value => use(value));
use(1); load().then(value => use(value));
const kept = load().then(value => value);
load(/* why */).then(value => use(value));
load().then(/* why */ value => use(value));
load().then(value => use(value) /* why */);
load().then(value => { /* why */ use(value); });
load().then(value => {
	'use strict';
	use(value);
});
load().then(value => use(`a
b`));
load().then(value => {
	use(`a
b`);
});
load().then(value => use('a\
b'));
load().then(value => use(/* a
b */ value));
load().then(value => { eval('value'); });
load().then(() => { eval('1'); });
anything(eval('1')).then(value => use(value));
{
	const value = load();
	value.then(value => use(value));
	value.then(() => { const value = 1; use(value); });
	value.then(other => { var value = other; });
	value.then(other => { let value = other; });
}
(async () => {
	(await load()).name;
	(await anything).then(value => use(value));
})();
function* generator() {
	(yield 1).then(value => use(value));
}
load().then(value => { var value; use(value); });
load().then(value => { function value() {} });
load().then(value => {	use(value);
	use(value); });

// in one line with the callback
load().then(value => { use(value); use(1); });
			load().then(value => use(value));
	load().then(value => {
		use(value);
	});

// not a promise
schema.then('a');
schema.catch('a');
schema.finally('a');
mixed.then(value => use(value));
nothing!.then(value => value);
void load().then(value => use(value));
void (load().then(value => use(value)));
(void load().then(value => use(value)), 1);
use(load().then(value => use(value)));
load().catch;
load().then;
const { then } = load();
anything[`then`](value => use(value));
const method = 'catch';
anything[method](value => use(value));
anything[anything](value => use(value));
class Base extends Promise<number> {
	run() {
		super.then(value => use(value));
	}
}
label: load().then(value => use(value));
if (anything) load().then(value => use(value));

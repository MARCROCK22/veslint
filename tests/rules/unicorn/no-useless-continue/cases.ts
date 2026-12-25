declare const a: boolean, b: boolean;
declare function f(...values: unknown[]): number;
declare const list: number[];

for (const item of list) {
	f(item);
	continue;
}
for (const item of list) {
	if (item) {
		f('ñ😀');
		continue;
	}
}
for (const item of list) {
	if (item) {
		f();
	} else if (a) {
		f();
		continue;
	} else {
		continue;
	}
}
for (const item of list) {
	if (item) continue;
}
for (const item of list) continue;
while (a) continue;
while (a) {
	continue
}
while (a) { f(); continue; }
do {
	f()
	continue
} while (a);
for (const key in {a: 1}) {
	f(key);
	{
		continue;
	}
}
for (;;) {
	f();
	continue; // comment
}
for (;;) {
	f(); // before
	continue;
	// after
}
for (;;) {
	continue /* inside */;
}
for (;;) {
	if (a) {
		continue;
	}
	f();
}
for (;;) {
	if (a) {
		continue;
	}
	;
}
for (;;) {
	try {
		f();
		continue;
	} catch {
		continue;
	} finally {
		continue;
	}
}
for (;;) {
	switch (f()) {
		case 1:
			continue;
		default: {
			continue;
		}
	}
}
outer: for (const item of list) {
	for (const other of list) {
		f(item, other);
		continue outer;
	}
	continue outer;
}
label: for (;;) {
	inner: {
		continue;
	}
}
for (;;) {
	inner: if (a) {
		continue;
	}
}
for (;;) {
	f();
	continue; f();
}
for (;;) {
	f(); continue; }
for (;;) {
	if (a) { continue; } else { f(); }
}
for await (const item of [Promise.resolve(1)]) {
	f(item as number);
	continue;
}
function inner() {
	for (const item of list) {
		if (a && b) {
			if (item) {
				continue;
			}
			continue;
		}
	}
}
class A {
	static {
		for (;;) {
			continue;
		}
	}
}
export {};

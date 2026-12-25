declare const a: boolean, b: boolean, n: number, u: unknown;
declare function f(...values: unknown[]): number;
declare const list: number[];

for (const item of list) {
	if (item) {
		f(item);
		f('ñ😀');
	}
}
for (const item of list) {
	f(item);
	if (!item) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item > n) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if ((item as number) <= n) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if ((item >= n)) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if ((item < n) as boolean) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item /* c */ < /* d */ n) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item === n) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item !== n && a) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (!(item && a)) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (!/* c */(item && a)) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (/* c */ item) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if ( // c
		item
	) {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item) /* c */ {
		f(item);
		f(item);
	}
}
for (const item of list) {
	if (item) {
		// first
		f(item);
		f(item); // second
	}
}
for (const item of list) {
	if (item) {
		f(item);
		f(item);
	}
	// after
}
for (const item of list) {
	if (item) {
		f(item);
		f(item);
	} // after
}
for (const item of list) { if (item) { f(item); f(item); } }
for (const item of list) { if (item) {
	f(item);
	f(item); // line
}}
for (const item of list) {
	if (item) {
		f(item);
		;
	}
}
for (const item of list) {
	if (item) f(item);
}
for (const item of list) {
	if (item) {
		f(item);
		f(item);
	} else {
		f();
	}
}
for (const item of list) {
	if (item) {
		f(item);
		continue;
	}
}
while (a) {
	if (b) {
		f();
		f();
		break;;
	}
}
do {
	if (b) {
		f();
		f();
	}
} while (a);
for (const key in {a: 1}) {
	if (key) {
		f();
		f();
	}
}
for (let i = 0; i < 1; i++) {
	if (i) {
		f();
		f();
	}
}
for (const item of list) {
	if (item) {
		const value = f(item);
		f(value);
	}
}
for (const item of list) {
	f(item);
	if (item) {
		const value = f(item);
		f(value);
	}
}
for (const item of list) {
	if (item) {
		const item = 1;
		f(item);
	}
}
for (const item of list) {
	if (item) {
		let {value, ...rest} = {value: 1, b: 2};
		f(value, rest);
	}
}
for (const item of list) {
	if (f(() => { const value = 1; return value; })) {
		const value = f(item);
		f(value);
	}
}
for (const item of list) {
	if (eval('item')) {
		const value = f(item);
		f(value);
	}
}
for (const item of list) {
	if (item) {
		function inner() {}
		inner();
	}
}
for (const item of list) {
	if (item) {
		class Inner {}
		f(Inner);
	}
}
for (const item of list) {
	if (item) {
		type T = number;
		f(item as T);
		f();
	}
}
for (const item of list) {
	if (item) {
		var value = item;
		f(value);
	}
}
for (const item of list) {
	if (item) {
		f(`a
b`);
		f();
	}
}
for (const item of list) {
	if (u instanceof Error) {
		f(u.message);
		f(item);
	}
}
for (const item of list)
	if (item) {
		f(item);
		f(item);
	}
function inFunction() {
  for (const item of list) {
    if (item ?? a) {
      f(item);

      if (a) {
        f(item);
      }
    }
  }
}

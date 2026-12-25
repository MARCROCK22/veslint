// unicorn/prefer-dispose

interface Resource extends Disposable { close(): void; dispose(): void; destroy(): void; end(): void; read(): string; asyncClose(): Promise<void> }
interface AsyncResource extends AsyncDisposable { close(): Promise<void>; read(): string }
interface Plain { close(): void; read(): string }
declare function open(): Resource;
declare function openAsync(): AsyncResource;
declare function openPlain(): Plain;
declare function openAny(): any;
declare function openMaybe(): Resource | undefined;
declare function openEither(): Resource | AsyncResource;
declare function openSome(): Resource | Plain;
declare function openBoth(): Resource & Plain;
declare function use(...values: unknown[]): void;

const top = open();
try {
	use(top);
} finally {
	top.close();
}

function one() {
	const file = open();
	try {
		use(file.read());

		use(1);
	} finally {
		file.close();
	}
}
function two() {
	const first = open();
	const second = open();
	try {
		use(first, second);
	} finally {
		second.close();
		first.close();
	}
}
function wrongOrder() {
	const first = open();
	const second = open();
	try {
		use(first, second);
	} finally {
		first.close();
		second.close();
	}
}
function methods() {
	{ const file = open(); try { use(file); } finally { file.dispose(); } }
	{ const file = open(); try { use(file); } finally { file.destroy(); } }
	{ const file = open(); try { use(file); } finally { file.end(); } }
	{ const file = open(); try { use(file); } finally { file.read(); } }
	{ const file = open(); try { use(file); } finally { file.close(1); } }
	{ const file = open(); try { use(file); } finally { file?.close(); } }
	{ const file = open(); try { use(file); } finally { file.close?.(); } }
	{ const file = open(); try { use(file); } finally { file['close'](); } }
	{ const file = open(); try { use(file); } finally { file[Symbol.dispose](); } }
	{ const file = open(); try { use(file); } finally { file[Symbol['dispose']](); } }
	{ const file = open(); try { use(file); } finally { file[Symbol.iterator](); } }
	{ const file = open(); try { use(file); } finally { file[Symbol.asyncDispose](); } }
	{ const file = open(); try { use(file); } finally { file!.close(); } }
	{ const file = open(); try { use(file); } finally { file.close().then(); } }
	{ const file = open(); try { use(file); } finally { file.close(), 1; } }
	{ const file = open(); try { use(file); } finally { void file.close(); } }
	{ const file = open(); try { use(file); } finally { } }
	{ const file = open(); try { use(file); } finally { file.close(); use(1); } }
	{ const file = open(); try { use(file); } finally { if (file) file.close(); } }
	{ const file = open(); try { use(file); } finally { file.close(); file.close(); } }
	{ const file = { file: open() }; try { use(file); } finally { file.file.close(); } }
}
async function awaited() {
	const file = openAsync();
	try {
		use(file.read());
	} finally {
		await file.close();
	}
	{
		const file = openAsync();
		try {
			await use(file.read());
		} finally {
			await file[Symbol.asyncDispose]();
		}
	}
	{
		const file = openAsync();
		try {
			use(file);
		} finally {
			file.close();
		}
	}
	{
		const file = open();
		const other = openAsync();
		try {
			use(file);
		} finally {
			await other.close();
			file.close();
		}
	}
	{
		const file = open();
		try {
			use(file);
		} finally {
			await file?.close();
		}
	}
	const inner = () => {
		const file = openAsync();
		try {
			use(file);
		} finally {
			file[Symbol.asyncDispose]();
		}
	};
}
class Holder {
	static {
		const file = open();
		try {
			use(file);
		} finally {
			file.close();
		}
		const other = openAsync();
		try {
			use(other);
		} finally {
			other[Symbol.asyncDispose]();
		}
	}
}
function types() {
	{ const file = openPlain(); try { use(file); } finally { file.close(); } }
	{ const file = openAny(); try { use(file); } finally { file.close(); } }
	{ const file = openMaybe(); try { use(file); } finally { file?.close(); } }
	{ const file = openEither(); try { use(file); } finally { file.close(); } }
	{ const file = openSome(); try { use(file); } finally { file.close(); } }
	{ const file = openBoth(); try { use(file); } finally { file.close(); } }
	{ const file: Plain = openBoth(); try { use(file); } finally { file.close(); } }
	{ const file: Resource = openAny(); try { use(file); } finally { file.close(); } }
}
function generic<T extends Resource, U>(make: () => T, other: () => U & Resource) {
	{ const file = make(); try { use(file); } finally { file.close(); } }
	{ const file = other(); try { use(file); } finally { file.close(); } }
}
function declarations(parameter: Resource) {
	try { use(parameter); } finally { parameter.close(); }
	try { use(top); } finally { top.close(); }
	try { use(1); } finally { missing.close(); }
	{ let file = open(); try { use(file); } finally { file.close(); } }
	{ var file = open(); try { use(file); } finally { file.close(); } }
	{ let file = open(); try { file = open(); } finally { file.close(); } }
	{ let file: Resource; try { use(1); } finally { file.close(); } }
	{ const { file } = { file: open() }; try { use(file); } finally { file.close(); } }
	{ const file = open(), other = open(); try { use(file); } finally { file.close(); } }
	{ const file = open(); use(1); try { use(file); } finally { file.close(); } }
	{ const file = open(); try { use(file); } finally { file.close(); } use(file); }
	{ const file = open(); try { use(file); } finally { file.close(); } use(1); }
	{ using file = open(); try { use(file); } finally { file.close(); } }
	{ const file = open(); { try { use(file); } finally { file.close(); } } }
	{ const file = open(); const other = 1; try { use(file); } finally { file.close(); } }
	{ const file = open(); if (file) try { use(file); } finally { file.close(); } }
	for (const file of [open()]) { try { use(file); } finally { file.close(); } }
	switch (1) {
		case 1:
			const file = open();
			try { use(file); } finally { file.close(); }
	}
}
function catching() {
	const file = open();
	try {
		use(file);
	} catch (error) {
		use(error);
	} finally {
		file.close();
	}
	{
		const file = open();
		try {
			use(`a
b`);
		} catch {
			use(1);
		}
		finally {
			file.close();
		}
	}
	{ const file = open(); try { use(file); } catch { use(1); } finally { file.close(); } }
	{
		const file = open();
		try {
			const file = 1;
			use(file);
		} catch {} finally {
			file.close();
		}
	}
}
function bodies() {
	const a = open();
	try {} finally { a.close(); }
	const b = open();
	try {
	} finally { b.close(); }
	const c = open();
	try {


		use(c);


	} finally { c.close(); }
	const d = open();
	try { use(d);
		use(1);
	} finally { d.close(); }
	const e = open();
	try {
		use(`a
		b`);
	} finally { e.close(); }
	const f = open();
	try {
		const f = 1;
		use(f);
	} finally { f.close(); }
	const g = open(); try {
		use(g);
	} finally { g.close(); }
	const h =
		open();
	try {
		use(h);
		{
			const h = 1;
		}
	} finally { h.close(); }
	const i = open();

	try {
  use(i);
			use(i);
	} finally { i.close(); }
}
function comments() {
	// a
	const a = open(); // b
	// c
	try {
		// d
		use(a); // e
		// f
	} finally {
		a.close();
	}
	const b = open();
	try {
		use(b);
	} finally {
		// g
		b.close();
	}
	const c = open();
	try /* h */ {
		use(c);
	} finally {
		c.close();
	}
	const d = open();
	try {
		use(d);
	} catch (error /* i */) {
		// j
	} finally {
		d.close();
	}
	const e = open();
	try {
		use(e);
	} catch (error) {
	} /* k */ finally {
		e.close();
	}
	const /* l */ f = /* m */ open();
	try { /* n */ } finally { f.close(); }
}
export const exported = open();
try {
	use(exported);
} finally {
	exported.close();
}
const topAsync = openAsync();
try {
	use(topAsync);
} finally {
	await topAsync.close();
}

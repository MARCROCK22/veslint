declare const promise: Promise<number>;
declare const log: (...values: unknown[]) => void;
declare const outer: { catch: (listener: (reason: unknown) => void) => void };
export {};

// Allowed names.
try {} catch {}
try {} catch (error) { log(error); }
try {} catch (error_) { log(error_); }
try {} catch (error__) { log(error__); }
try {} catch (fsError) { log(fsError); }
try {} catch (fsError__) { log(fsError__); }
try {} catch (myerror) { log(myerror); }
try {} catch (_) {}
try {} catch ({ message }) { log(message); }
try {} catch ([first]) { log(first); }

// A name that is not `error`, with its type and its references.
try {} catch (err) { log(err); }
try {} catch (err: unknown) { log(err); }
try {} catch (e: any) { log(e, { e }, [e], `${e}`, e as Error, <Error>e, e!, e satisfies unknown); }
try {} catch (_) { log(_); }
try {} catch (__) {}
try {} catch (_e) {}
try {} catch (errors) { log(errors); }
try {} catch (Error_) { log(Error_); }
try {} catch (exception /* why */) { throw exception; }
try {} catch (e) { const { message = e } = {} as { message?: unknown }; log(message); }
try {} catch (e) { ({ e } = { e: 1 }); e = 2; }

// `error` is taken in the body, above, or by a use of an outer one.
try {} catch (e) { const error = 1; log(error, e); }
try {} catch (e) { const error = 1; log(error); }
try {} catch (e) { log(error); }
try {} catch (e) { log(error, error_, e); }
declare const error: unknown, error_: unknown;
function nested(error: unknown) {
	try {} catch (e) { log(e); }
	try {} catch (e) { log(e, error); }
	try {} catch (e) {
		try {} catch (e) { log(e); }
		log(e);
	}
	try {} catch (first) {
		try {} catch (second) { log(first, second); }
	}
}
log(nested);

// Promises.
promise.catch(e => log(e));
promise.catch((e) => { log(e); });
promise.catch(function (e) { log(e); });
promise.catch(function named(e) { log(e); });
promise.catch(async (e: Error) => { log(e); });
promise.catch((e?: Error) => { log(e); });
promise.catch((e: Error, other?: unknown) => log(e, other));
promise.then(() => {}, e => log(e));
promise.then(function () {}, function (e) { log(e); });
promise.then(value => log(value), e => { throw e; });
promise.then(undefined, (e: unknown) => log(e));
outer.catch(e => log(e));
(promise as Promise<string>).catch(e => log(e));
promise?.catch(e => log(e));
promise.catch((_) => {});
promise.catch(_ => log(_));
promise.catch((fsError) => log(fsError));

// Not the parameter of a catch.
promise.then(e => log(e));
promise.then((e) => log(e), undefined);
promise.catch(({ message }) => log(message));
promise.catch((e = new Error('a')) => log(e));
promise.catch((...e) => log(e));
// @ts-expect-error: one argument too many.
promise.catch(e => log(e), 1);
promise.catch?.(e => log(e));
promise['catch'](e => log(e));
promise.finally(() => {});
promise.catch(log.bind(null, (e: unknown) => log(e)));

// A direct eval may use the name: no fix.
try {} catch (e) { eval('e'); }
promise.catch(e => eval('e'));
try {} catch (e) { window.eval('e'); }
promise.catch((e, value = eval('e')) => log(e, value));

// Types of the same name, decorators, and a class inside.
try {} catch (e) {
	type e = string;
	const value: e = '';
	log(value, e);
}
try {} catch (e) {
	class A { e = e; [`${e}`]() { return e; } }
	log(A, { e: e, f: { e } }, (e: number) => e);
}
try {} catch (e) { type T = typeof e; const x: T = e; log(x); }

// eslint-disable-next-line unicorn/catch-error-name
try {} catch (e) { log(e); }

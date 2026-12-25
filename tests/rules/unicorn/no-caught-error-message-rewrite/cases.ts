export {};
declare function work(): void;
declare const cond: boolean, other: Error, key: string;

try { work(); } catch (error: any) { error.message = 'a'; throw error; }
try { work(); } catch (error: any) {
	(error as Error).message = 'first';
	(<any>error)['message'] += ' second';
	work();
	throw error as Error;
}
try { work(); } catch (error: any) {
	((error.message = 'a') as string);
	throw (error)!;
}
try { work(); } catch (error: any) {
	(error.message as any) = 'a';
	(error?.message);
	throw error satisfies Error;
}
try { work(); } catch (error: any) {
	if (cond) {
		error.message = 'a';
	} else if (cond) {
		error.message = 'b';
	} else error.message = 'c';
	throw error;
}
try { work(); } catch (error: any) {
	if (cond) { error.message = 'é'; } else { (error)[`message`] = '日本'; }
	throw error;
}
try { work(); } catch (error: any) {
	if (cond) { { error.message = 'a'; } } else { ; error.message = 'b'; }
	throw error;
}
try { work(); } catch (error: any) {
	{ error.message = 'a'; }
	throw error;
}
try { work(); } catch (error: any) {
	if (cond) error.message = 'a';
	;
	throw error;
}
try { work(); } catch (error: any) {
	error.message = 'a';
	error = other;
	throw error;
}
try { work(); } catch (error: any) {
	error.message = 'a';
	if (cond) throw error;
	else { error.message = 'b'; throw error; }
}
try { work(); } catch (error: any) {
	try { work(); } catch { error.message = 'a'; throw error; }
	try { work(); } catch (error: any) { error.message = 'b'; throw error; }
	try { work(); } catch (inner: any) { error.message = inner.message; inner.message = 'c'; throw error; }
}
try { work(); } catch (error: any) {
	const run = function () { error.message = 'a'; throw error; };
	const arrow = () => { error.message = 'a'; throw error; };
	class A { [(() => { error.message = 'a'; throw error; })()] = 1; }
	label: { error.message = 'a'; throw error; }
}
try { work(); } catch (error: any) {
	var x = error.message = 'a';
	error[key] = 'b';
	error['mess' + 'age'] = 'c', error.message = 'd';
	error.message++;
	throw error;
}
try { work(); } catch ({message, error}: any) { error.message = message; throw error; }
namespace N {
	try { work(); } catch (error: any) { error.message = 'a'; throw error; }
}

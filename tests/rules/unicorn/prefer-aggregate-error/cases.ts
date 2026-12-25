export {};
declare const cond: boolean, cause: unknown, message: string, options: ErrorOptions, limit: number;
declare function getErrors(): Error[];
declare function getAny(): any;
class ValidationError extends Error { code = 1; }
class Lookalike { name = ''; message = ''; }
interface Collected extends Array<Error> {}
type Alias = readonly TypeError[];

function lengths(errors: Error[]) {
	if (errors.length) { throw new Error(); }
	if (errors.length > 0) throw new Error('é failed');
	if (errors.length >= 1) { throw new Error('a', {cause}); }
	if (errors.length >= 0) { throw new Error('a'); }
	if (errors.length !== 0) { throw new Error('a'); }
	if (errors.length != 0) { throw new Error('a'); }
	if (errors.length !== 1) { throw new Error('a'); }
	if (0 < errors.length) { throw new Error('a'); }
	if (1 <= errors.length) { throw new Error('a'); }
	if (0 !== errors.length) { throw new Error('a'); }
	if (errors.length > -1) { throw new Error('a'); }
	if (errors.length > (1 as number)) { throw new Error('a'); }
	if (errors.length > 0n) { throw new Error('a'); }
	if (cond && errors.length && (limit && errors)) { throw new Error('a'); }
	if (cond && (errors.length > 0 && limit)) { throw new Error('a'); }
	if (errors.length && errors.length > 0) { throw new Error('a'); }
	if (errors.length || cond) { throw new Error('a'); }
	if ((errors.length && cond) as boolean) { throw new Error('a'); }
	if (errors?.length) { throw new Error('a'); }
	if (errors!.length) { throw new Error('a'); }
	if ((errors as Error[])['length']) { throw new Error('a'); }
}
function thrown(errors: Error[]) {
	if (errors.length) { throw Error('a'); }
	if (errors.length) { throw new Error('a') as Error; }
	if (errors.length) { throw (new Error('a')); }
	if (errors.length) { throw new Error; }
	if (errors.length) { throw new Error('a', options, 1); }
	if (errors.length) { throw new Error(...getAny()); }
	if (errors.length) { throw new TypeError('a'); }
	if (errors.length) { throw new globalThis.Error('a'); }
	if (errors.length) { throw new (Error)('a'); }
	if (errors.length) { throw new Error<string>('a'); }
	if (errors.length) { { throw new Error('a'); } }
	if (errors.length) { ; throw new Error('a'); }
	if (errors.length) { throw new Error(/* message */ 'a'); }
	if (errors.length) { throw new Error('a' /* after */); }
	if (errors.length) { throw new Error((cond, 'a'), ((cond, options))); }
	if (errors.length) { throw new Error(
		'a',
		{
			cause,
		},
	); } else if (errors.length > 1) throw new Error('b');
}
function names(failures: Error[], validationErrors: Error[], errorList: Error[], ErrorCollection: Error[], errorsList: Error[]) {
	if (failures.length) { throw new Error('a'); }
	if (validationErrors.length) { throw new Error('a'); }
	if (errorList.length) { throw new Error('a'); }
	if (ErrorCollection.length) { throw new Error('a'); }
	if (errorsList.length) { throw new Error('a'); }
	if (validationErrors.length && errorList.length) { throw new Error('a'); }
}
function types<T extends Error, U extends Error[], V>(aErrors: T[], bErrors: U, cErrors: V[], dErrors: ValidationError[], eErrors: Lookalike[],
	fErrors: Collected, gErrors: Alias, hErrors: (Error | string)[], iErrors: (Error & {a: 1})[], jErrors: [Error, ...TypeError[]], kErrors: [],
	lErrors: any, mErrors: any[], nErrors: never[], oErrors: Error[] | undefined, pErrors: Set<Error>, qErrors: Error[] | TypeError[],
	rErrors: ReadonlyArray<Error>, sErrors: Array<DOMException>, tErrors: AggregateError[], uErrors: Error[][], ...vErrors: Error[]) {
	if (aErrors.length) { throw new Error('a'); }
	if (bErrors.length) { throw new Error('a'); }
	if (cErrors.length) { throw new Error('a'); }
	if (dErrors.length) { throw new Error('a'); }
	if (eErrors.length) { throw new Error('a'); }
	if (fErrors.length) { throw new Error('a'); }
	if (gErrors.length) { throw new Error('a'); }
	if (hErrors.length) { throw new Error('a'); }
	if (iErrors.length) { throw new Error('a'); }
	if (jErrors.length) { throw new Error('a'); }
	if (kErrors.length) { throw new Error('a'); }
	if (lErrors.length) { throw new Error('a'); }
	if (mErrors.length) { throw new Error('a'); }
	if (nErrors.length) { throw new Error('a'); }
	if (oErrors.length) { throw new Error('a'); }
	if (pErrors.length) { throw new Error('a'); }
	if (qErrors.length) { throw new Error('a'); }
	if (rErrors.length) { throw new Error('a'); }
	if (sErrors.length) { throw new Error('a'); }
	if (tErrors.length) { throw new Error('a'); }
	if (uErrors.length) { throw new Error('a'); }
	if (vErrors.length) { throw new Error('a'); }
}
{
	const errors = getErrors(), otherErrors = [new Error('a')], mixedErrors = [new Error('a'), 'b'], {length, ...restErrors} = getErrors();
	let laterErrors;
	laterErrors = getErrors();
	if (errors.length) { throw new Error('a'); }
	if (otherErrors.length) { throw new Error('a'); }
	if (mixedErrors.length) { throw new Error('a'); }
	if (laterErrors.length) { throw new Error('a'); }
	if (restErrors.length) { throw new Error('a'); }
	if (errors.filter(Boolean).length) { throw new Error('a'); }
}
function shadowed(errors: Error[], Error: any) {
	if (errors.length) { throw new Error('a'); }
}
function shadowedAggregate(errors: Error[], AggregateError: any) {
	if (errors.length) { throw new Error('a'); }
}
{
	type Error = string;
	type AggregateError = string;
	const errors: Error[] = [], realErrors: TypeError[] = [];
	if (errors.length) { throw new Error('a'); }
	if (realErrors.length) { throw new Error('a'); }
}

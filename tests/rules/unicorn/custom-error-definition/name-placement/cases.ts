// unicorn/custom-error-definition with checkNamePlacement (81.0.2): `name` is a property of the class,
// not an assignment of its constructor.
export class AssignedError extends Error {
	constructor(message?: string, options?: ErrorOptions) {
		super(message, options);
		this.name = 'AssignedError';
	}
}
export class PropertyError extends Error {
	name = 'PropertyError';
}
export class GetterError extends Error {
	get name() { return 'GetterError'; }
}
export class CommentedError extends Error {
	constructor(message?: string) {
		super(message);
		// keep
		this.name = 'CommentedError';
	}
}
export class WrongError extends Error {
	constructor(message?: string) {
		super(message);
		this.name = 'OtherError';
	}
}
export class LateError extends Error {
	readonly code: number;
	constructor(message: string, code: number) {
		super(message);
		this.code = code;
		this.name = 'LateError';
	}
}

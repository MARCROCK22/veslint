// unicorn/no-useless-error-capture-stack-trace: a subclass of a built-in error already captures its
// stack trace; `Error.captureStackTrace(this, …)` in its constructor does nothing more.
export class MyError extends Error {
  constructor(message: string) {
    super(message);
    Error.captureStackTrace(this, MyError);
  }
}
export class TargetError extends TypeError {
  constructor() {
    super();
    Error.captureStackTrace(this, new.target);
  }
}
export class ConstructorError extends RangeError {
  constructor() {
    super();
    Error.captureStackTrace(this, this.constructor);
  }
}
export const Expression = class Named extends Error {
  constructor() {
    super();
    if (true) Error.captureStackTrace(this, Named);
  }
};

// Not reported.
export class Other extends Error {
  constructor() {
    super();
    Error.captureStackTrace(this, Other.prototype.constructor);
    Error.captureStackTrace(this);
    Error.captureStackTrace({}, Other);
    function inner(this: unknown) {
      Error.captureStackTrace(this, Other);
    }
    inner;
  }
  method() {
    Error.captureStackTrace(this, Other);
  }
}
class Base {}
export class NotAnError extends Base {
  constructor() {
    super();
    Error.captureStackTrace(this, NotAnError);
  }
}

// 79.0.0: arrow functions run later, comments keep the statement, semicolons, optional chains.
export class ArrowError extends Error {
  constructor() {
    super();
    const capture = () => Error.captureStackTrace(this, ArrowError);
    capture();
  }
}
export class CommentError extends Error {
  constructor() {
    super();
    Error.captureStackTrace(this, /* keep */ CommentError);
  }
}
export class SemicolonError extends Error {
  constructor() {
    super()
    Error.captureStackTrace(this, SemicolonError)
    ;[1].forEach(String)
  }
}
export class ChainError extends Error {
  constructor() {
    super();
    Error.captureStackTrace?.(this, ChainError);
  }
}

// 81.0.2: a computed key of an inner class is evaluated in the constructor, with its `this`.
export class Outer81 extends Error {
	constructor() {
		super();
		class Inner81 { [String(Error.captureStackTrace(this, new.target))]() {} }
		new Inner81();
	}
}

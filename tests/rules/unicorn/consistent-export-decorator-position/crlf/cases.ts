declare function a(value: unknown, context?: unknown): any;
declare function b(...values: unknown[]): any;
@a
export class C1 {}
@a export class C2 {}
export @a class C3 {}
@a
@b() export class C4 {}
@a @b()
export class C5 {}
@a export @b() class C6 {}
@a
export @b() class C7 {}
export
	@a class C8 {}
export @a
@b()
class C9 {}
@b(
	1,
) export class C10 {}
@b(
	1,
)
export class C11 {}
export @b(class {}, `
`) class C12 {}
@a export abstract class C13 {}
export @a abstract class C14 {}
export abstract /* a */ class C15 {}
@a /* b */ export class C16 {}
@a export /* b */ class C17 {}
export /* b */ @a class C18 {}
export @a /* b */ class C19 {}
export @a class /* b */ C20 {}
@b(/* b */) export class C21 {}
@b(@a class {}) export class C22 {}
	@a export class C23 {}
 	 export @a @b() class C24 {}
b(); @a export class C25 {}
/* 😀 */ @a export class C26 {}
@a export class C27 { @a x = 1; @b() y() {} }
@(a) export class C28<T> extends Array<T> {}
@a.b export class C29 {}
@a// b
export class C30 {}
namespace N1 {
	@a export class C31 {}
		export @a class C32 {}
}
export { N1 };
class C33 {}
@a class C34 {}
export { C33, C34 };
export const c35 = @a class {};

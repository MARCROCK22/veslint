<script lang="ts">
	let a: any = $state(1);
	l: { function f() {} }
	m: { const f = () => { m: { a; } }; }
	class A { constructor(); constructor(b?: any) {} }
	class B { get #x() { return 1; } set #x(v) {} has(b: any) { return #x in b; } }
	class C { static
	b = 1 }
	class D { constructor(private b: any) {} }
	function g(this: any, b: any): void;
	function g(this: any, b: any) { var b: any = 1; }
	abstract class E { abstract m(): void; [k: string]: any; }
	enum F { G }
	namespace H { export const b = 1; }
	const i = /[a--b]/v;
	const ªµ℮·ৼ = 1;
</script>

<p>{a}</p>

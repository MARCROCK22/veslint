<script module lang="ts">
	declare function a(value: unknown, context?: unknown): any;
	declare function b(...values: unknown[]): any;
	export @a class C1 {}
	@a
	export class C2 {}
	@a @b() export class C3 {}
</script>

<script lang="ts">
	const value = @a class {};
</script>

<p>{value}{@html String(class {})}</p>

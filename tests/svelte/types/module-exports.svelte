<script lang="ts" module>
	export type Shared = { a: number };
	export const load = (): Shared => ({ a: 1 });
	export class Model { static create(): Model { return new Model() } }
	export namespace Model { export type Options = { x: 1 } }
	let options: Model.Options = { x: 1 };
</script>

<script lang="ts">
	const s = load();
	class Inner { options!: Inner.Options }
	namespace Inner { export type Options = { y: 1 } }
	type Unwrap<T> = T extends Promise<infer U extends { a: (x: infer V) => void }> ? [U, V] : never;
	let u: Unwrap<Promise<{ a: (x: 1) => void }>> | Inner.Options | undefined;
</script>

{s.a}{options}{u}

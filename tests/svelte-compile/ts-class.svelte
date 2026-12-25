<script lang="ts">
	abstract class A {
		abstract x: number;
		abstract m(): void;
		declare y: string;
		[key: string]: unknown;
		z?: number = $state(1);
		o(a: number): void;
		o(a: string): void;
		o(a: unknown) { return a; };
	}
	let a = $state<A>();
</script>
<p>{a!.x}{(a as A).y}{(a satisfies A).z}</p>

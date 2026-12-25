<script lang="ts">
	let a: any = $state(1);
	const f = <T,>(
		b: T,
		{ c, d }: { c: number; d: string },
		...[e, c]: number[]
	): void => {};
</script>

<p>{a}{f}</p>

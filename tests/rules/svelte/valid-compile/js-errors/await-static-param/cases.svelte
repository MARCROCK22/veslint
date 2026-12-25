<script lang="ts">
	let a: any = $state(1);
	async function f(b = await a) {}
</script>

<p>{a}</p>

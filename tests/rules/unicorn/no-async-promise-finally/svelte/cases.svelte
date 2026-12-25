<script module lang="ts">
	declare const promise: Promise<number>;
	declare const other: { finally(callback: () => void): void };
	async function clean() {}
	promise.finally(async () => {});
</script>

<script lang="ts">
	const arrow = async () => {};
	promise.finally(clean);
	promise.finally(arrow);
	other.finally(async () => {});
	$: promise.finally(async () => {});
</script>

<button onclick={() => promise.finally(async () => {})}>a</button>
{promise.finally(clean)}
{#await promise.finally(arrow) then value}{value}{/await}
<p title={String(other.finally(arrow))}>b</p>

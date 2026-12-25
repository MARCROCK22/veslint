<script lang="ts">
	let count = 0;
	let other = 1;
	count++;
	other++;

	count = other;
	function f(): void {
		count++;
		other++;
	}
</script>

<button
	on:click={() => {
		f();
		return other;
	}}>{count}</button
>
{#if [1].some((n) => {
	f();
	return n > count;
})}<b>some</b>{/if}

<script module lang="ts">
	let shared = 1 as number;
	if (shared) { shared = 2; } else { shared = 2 }
</script>

<script lang="ts">
	let { value }: { value: number } = $props();
	function read() {
		if (value) { return 'é'; } else if (shared) { return 'é' } return '';
	}
	if (shared) { read(); }
	else { read() }
</script>

<button onclick={() => { if (value) { read(); } else { read(); } }}>{read()}</button>
{#if value}{read()}{:else}{read()}{/if}

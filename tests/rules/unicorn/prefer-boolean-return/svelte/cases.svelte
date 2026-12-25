<script module lang="ts">
	const shared = 1 as number;
	export function first() { if (shared) return true; return false; }
</script>

<script lang="ts">
	let { value }: { value: string } = $props();
	function read() {
		if (value === 'é') { return false; } else { return true; }
	}
</script>

<button onclick={() => { if (value) { return true; } return false; }}>{read()}{first()}</button>

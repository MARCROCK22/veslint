<script module lang="ts">
	let shared = 1 as number;
	if (shared) {
		shared;
		shared = 2;
	} else {
		shared;
		shared = 3;
	}
</script>

<script lang="ts">
	let { value }: { value: number } = $props();
	function read() {
		if (value) {
			shared = 2;
			return 'é';
		} else {
			shared = 3;
			return 'é';
		}
	}
	if (shared) {
		shared = 2;
		read();
	} else {
		shared = 3;
		read();
	}
</script>

<button onclick={() => { if (value) { read(); shared++; } else { read(); shared--; } }}>{read()}</button>

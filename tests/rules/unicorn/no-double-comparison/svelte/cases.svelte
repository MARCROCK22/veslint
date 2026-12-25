<script module lang="ts">
	const shared = 1 as number;
	const first = shared === 1 || shared < 1;
</script>

<script lang="ts">
	let { value }: { value: number } = $props();
	const last = value <= shared && shared <= value
</script>

<p title={value < shared || value > shared ? 'é' : ''}>{value >= 1 && value !== 1}{first}{last}</p>

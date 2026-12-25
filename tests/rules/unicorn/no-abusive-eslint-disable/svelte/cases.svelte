<!-- eslint-disable-next-line -->
<script module lang="ts">
	export const first = 1; // eslint-disable-line
</script>

<script lang="ts">
	/* eslint-disable-next-line */
	let value: number = $state(1);
	// eslint-disable-next-line no-eval
	let other: number = $state(1);
</script>

<!-- eslint-disable-line -->
<p title={/* eslint-disable-line */ value}>{other /* eslint-disable-line */}</p>
{#if value /* eslint-disable-line no-eval */}
	{other
		// eslint-disable-next-line
	}
{/if}
<style>
	/* eslint-disable-next-line */
	p {
		color: red;
	}
</style>

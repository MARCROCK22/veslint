<script module lang="ts">
	export const start = Temporal.Now.instant().add({days: 1});
</script>

<script lang="ts">
	const now = Temporal.Now.instant();
	const later = now.add({days: 1});
	const total = Temporal.Duration.from('PT5H').total({unit: 'month'});
</script>

<p>{now.add({days: 2})} {later} {total}</p>
<button onclick={() => now.subtract({weeks: 2})}>{start}</button>

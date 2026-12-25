<script module lang="ts">
	export const created = new Date();
	export const parsed = Date.parse('2024-01-01');
</script>

<script lang="ts">
	const started = Date.now();
	const later = new Date(started);
	const day = later.getDate();
</script>

<p title={new Date(0).toISOString()}>{new Date()} {Date.now()} {later.getTime()} {day}</p>
<button onclick={() => later.setTime(0)}>{later instanceof Date}</button>

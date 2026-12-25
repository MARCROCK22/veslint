<script module lang="ts">
	const zone = Temporal.Now.zonedDateTimeISO();
	export const day = Temporal.PlainDate.from(zone);
</script>

<script lang="ts">
	const zoned = Temporal.Now.zonedDateTimeISO();
	const instant = Temporal.Instant.fromEpochMilliseconds(zoned.epochMilliseconds);
	const date = new Temporal.PlainDate(zoned.year, zoned.month, zoned.day)
</script>

<p>{Temporal.PlainDate.from(zoned)} {instant} {date}</p>
<button onclick={() => Temporal.PlainTime.from(zoned)}>{day}</button>

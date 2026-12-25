<script lang="ts">
const zone = Temporal.Now.zonedDateTimeISO();
export const day = Temporal.PlainDate.from(zone);
</script>

<script setup lang="ts">
const zoned = Temporal.Now.zonedDateTimeISO();
const instant = Temporal.Instant.fromEpochMilliseconds(zoned.epochMilliseconds);
const date = new Temporal.PlainDate(zoned.year, zoned.month, zoned.day);
</script>

<template>
  <p @click="() => { Temporal.PlainTime.from(zoned); }">{{ Temporal.PlainDate.from(zoned) }} {{ instant }} {{ date }}</p>
</template>

<script lang="ts">
export const start = Temporal.Now.instant().add({days: 1});
</script>

<script setup lang="ts">
const now = Temporal.Now.instant();
const later = now.add({days: 1});
const total = Temporal.Duration.from('PT5H').total({unit: 'month'});
</script>

<template>
  <p @click="() => { now.add({days: 2}); }">{{ now.add({days: 2}) }} {{ later }} {{ total }}</p>
</template>

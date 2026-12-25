<script lang="ts">
const shared = new Set([1, 2]);
export const inModule = Array.from(shared).map(value => value * 2);
</script>
<script setup lang="ts">
const doubled = [];
for (const value of shared) doubled.push(value * 2);
const names = Array.from(shared).map((value, index) => `ñ${value}${index}😀`);
</script>
<template>
  <p :title="String(Array.from(shared).map(value => value * 2))">{{ doubled }}{{ names }}{{ Array.from(shared).map(value => value * 2) }}</p>
</template>

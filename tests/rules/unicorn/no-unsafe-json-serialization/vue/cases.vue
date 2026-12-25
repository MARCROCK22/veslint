<script lang="ts">
export const save = (map: Map<string, number>) => JSON.stringify(map);
</script>

<script setup lang="ts">
const seen = new Set([1]);
const text = JSON.stringify({ seen, big: 1n });
</script>

<template>
  <a :title="JSON.stringify(new Map())">{{ text }} {{ JSON.stringify(seen) }} {{ JSON.stringify({ a: [undefined] }) }}</a>
</template>

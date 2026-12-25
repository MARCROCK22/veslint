<script lang="ts">
const shared = new Set(['é😀']);
const own = new Set(['a']);
export const all = new Set([...shared, ...own]);
</script>
<script setup lang="ts">
const common = new Set([...own].filter(x => shared.has(x)));
const isSubset = [...own].every(x => shared.has(x));
</script>
<template>
  <p :title="new Set([...shared, ...own])">ñ {{ [...own].some(x => shared.has(x)) }}</p>
  <p v-if="own.intersection(shared).size === 0">{{ new Set([...new Set(), ...new Set()]) }}</p>
</template>

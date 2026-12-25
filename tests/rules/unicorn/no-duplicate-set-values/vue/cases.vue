<script lang="ts">
export const shared = new Set(['é😀', 'é😀']);
</script>
<script setup lang="ts">
const x = 1;
const own = new Set([x, 1, , ,]);
</script>
<template>
  <p :title="new Set([1, 1])">ñ {{ new Set([x, x]) }}</p>
  <p v-for="y in new Set(['ñ', 'ñ'])" :key="y" @click="new Set([own, own])">{{ y }}</p>
</template>

<script lang="ts">
const shared = new Map<string, string>();
export const keys = Object.keys(shared);
</script>
<script setup lang="ts">
const seen = new Set(['é😀']);
const values = () => Object.values(seen);
</script>
<template>
  <p :title="Object.keys(shared)">ñ {{ Object.entries(seen) }}</p>
  <i v-for="x in Object.keys(new Map())">{{ Object.keys(new Set(['é'])) }}</i>
</template>

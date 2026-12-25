<script lang="ts">
export const cache = new Map<string, string[]>();
cache.getOrInsert('é😀', new Array<string>());
</script>
<script setup lang="ts">
const create = (key: string) => [key];
const key = 'ñ';
const value = cache.getOrInsert(key, create(key));
const other = cache.getOrInsert(key, []);
</script>
<template>
  <p :title="cache.getOrInsert(key, create('a'))">ñ {{ cache.getOrInsert(key, create(key)) }}</p>
  <p @click="cache.getOrInsert(key, create(key))">{{ value }}</p>
</template>

<script lang="ts">
const shared = new Map<string, object>([['é😀', {}]]);
export const has = shared.get('a') !== undefined;
</script>
<script setup lang="ts">
const parameters = new URLSearchParams('?ñ');
const missing = parameters.get('a') === null;
const lists = new Map<string, number[]>();
if (lists.get('a')) {}
const other = shared.get('b') == null;
</script>
<template>
  <p v-if="lists.get('a')" :title="lists.get('a') !== undefined">{{ parameters.get('ñ') !== null }}</p>
  <p v-else-if="new Headers().get('a') !== null">{{ new Map([['a', {}]]).get('a') !== undefined }}</p>
</template>

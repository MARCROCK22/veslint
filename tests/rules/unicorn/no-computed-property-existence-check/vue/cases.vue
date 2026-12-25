<script lang="ts">
const shared: Record<string, string> = {};
export const has = (key: string) => key in shared;
</script>
<script setup lang="ts">
const key = 'é😀'.trim();
if (shared[key]) { }
const missing = !shared[key];
</script>
<template>
  <p v-if="shared[key]" :title="key in shared">ñ {{ !shared[key] }}</p>
  <button @click="if (shared[key]) shared[key] = 'a'">😀</button>
</template>

<script lang="ts">
const shared = new Map<string, string>();
export const read = (a: string, b: string) => shared.has(a) ? shared.get(b) : 'é😀';
</script>
<script setup lang="ts">
const a = 'a', b = 'b';
if (shared.has(a)) { shared.get(b); }
if (shared.has(a)) { shared.get(a); }
</script>
<template>
  <p :title="shared.has(a) && shared.get(b)">ñ {{ shared.has('a') ? shared.get('b') : '' }}</p>
  <button @click="if (shared.has('é')) shared.get('e')">😀</button>
</template>

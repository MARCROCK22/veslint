<script lang="ts">
globalThis.a = 1;
export const a = 1;
Object.assign(globalThis, { a: 1 });
</script>
<script setup lang="ts">
globalThis.b = 1;
const show = 1;
</script>
<template>
  <p @click="globalThis.c = 1">{{ show }}</p>
</template>

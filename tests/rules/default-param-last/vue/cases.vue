<script lang="ts">
export function outer(a = 1, b: string) { return a + b; }
</script>
<script setup lang="ts">
const inner = (a = 1, b: string) => a + b;
</script>
<template><button @click="(a = 1, b) => inner(a, b)">{{ outer(1, '') }}</button></template>

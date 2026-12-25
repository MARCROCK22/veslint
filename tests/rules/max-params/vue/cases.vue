<script lang="ts">
export function outer(a: string, b: string, c: string, d: string) { return a + b + c + d; }
</script>
<script setup lang="ts">
const inner = (a: string, b: string, c: string, d: string) => a + b + c + d;
</script>
<template><button @click="(a, b, c, d) => inner(a, b, c, d)">{{ outer('', '', '', '') }}</button></template>

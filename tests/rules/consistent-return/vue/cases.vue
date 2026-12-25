<script lang="ts">
export function outer(a: string) { if (a) return 1; }
</script>
<script setup lang="ts">
const inner = (a: string) => { if (a) return 1; return; };
</script>
<template><button @click="() => { if (inner('')) return 1; }">{{ outer('') }}</button></template>

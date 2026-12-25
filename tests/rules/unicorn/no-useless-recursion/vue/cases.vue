<script lang="ts">
export function outer(n: number): number { return outer(n - 1); }
</script>
<script setup lang="ts">
function count(n: number): number { const text = 'ñ 😀'; return n ? n : count(n + text.length); }
function down(n: number): number { const text = 'ñ 😀'; if (n) { return down(n - text.length); } return 0; }
</script>
<template><button @click="function again() { return again(); }">{{ count(1) + down(1) }}</button></template>

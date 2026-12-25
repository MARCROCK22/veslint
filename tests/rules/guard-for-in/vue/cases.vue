<script lang="ts">
export const o = {};
for (const x in o) x;
</script>
<script setup lang="ts">
for (const x in o) { x; }
</script>
<template><p v-for="(x, y) in o" @click="() => { for (const k in o) k; }">x</p></template>

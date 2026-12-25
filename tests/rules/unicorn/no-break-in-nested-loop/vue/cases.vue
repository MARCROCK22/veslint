<script setup lang="ts">
const list = [1, 2];
/* ñ 😀 */ for (const a of list) for (const b of list) { if (a === b) break; }
</script>
<template><p @click="() => { for (;;) for (;;) break; }">{{ list }}</p></template>

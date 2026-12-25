<script lang="ts">
for (const x of [1]) continue;
</script>
<script setup lang="ts">
for (const x of [1]) { continue; }
</script>
<template><p @click="() => { for (;;) continue; }">x</p></template>

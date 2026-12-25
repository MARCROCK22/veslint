<script lang="ts">
export async function a() { while (a) await a(); }
</script>
<script setup lang="ts">
while (a) { await a(); }
</script>
<template><p v-for="x in [1]" @click="async () => { while (x) await a(); }">x</p></template>

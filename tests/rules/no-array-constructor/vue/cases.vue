<script lang="ts">
export const outer = new Array(1, 2);
</script>
<script setup lang="ts">
let inner = Array(...outer)
Array(1, 2)
</script>
<template><button @click="() => { inner = Array(1, 2) }">{{ Array(1, 2) }}</button></template>

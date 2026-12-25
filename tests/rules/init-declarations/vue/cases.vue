<script lang="ts">
export let outer: number;
</script>
<script setup lang="ts">
let inner;
let other = 1;
</script>
<template><button @click="() => { let local; }">{{ inner }}{{ other }}</button></template>

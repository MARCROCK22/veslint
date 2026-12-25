<script lang="ts">
declare const valueA: unknown;
const isErrorA = valueA instanceof Error;
</script>
<script setup lang="ts">
declare const valueB: unknown;
const isErrorB = valueB instanceof Error;
</script>
<template>
  <button @click="() => { valueB instanceof Error; }">a</button>
</template>

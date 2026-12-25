<script lang="ts">
globalThis.aA = 1;
function writeA() { window['bA'] += 1; }
</script>
<script setup lang="ts">
globalThis.aB = 1;
function writeB() { window['bB'] += 1; }
</script>
<template>
  <button @click="() => { globalThis.c = 1; }">a</button>
</template>

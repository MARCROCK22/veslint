<script lang="ts">
let topA = 0;
function setA() {
  topA = 1;
  let inner = 1;
  inner = 2;
}
topA = 2;
</script>
<script setup lang="ts">
let topB = 0;
function setB() {
  topB = 1;
  let inner = 1;
  inner = 2;
}
topB = 2;
</script>
<template>
  <button @click="() => { topA = 1; topB++; let inner = 1; inner = 2; }">a</button>
</template>

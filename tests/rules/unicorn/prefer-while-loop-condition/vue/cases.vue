<script setup lang="ts">
let count = 0; /* ñ 😀 */ while (true) {
  if (count > 1) break;
  count++;
}
</script>
<template><p @click="() => { while (true) { if (count) break; count++; } }">{{ count }}</p></template>

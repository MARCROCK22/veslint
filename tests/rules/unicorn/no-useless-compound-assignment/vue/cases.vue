<script lang="ts">
let shared = 1;
shared += 0;
</script>
<script setup lang="ts">
let count = 0; /* ñ 😀 */ count += 0;
count *= 1;
if (shared) {
  count -= 0;
}
</script>
<template><p @click="count += 0">{{ count }}</p></template>

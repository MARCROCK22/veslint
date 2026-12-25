<script lang="ts">
const early = new AbortController();
setTimeout(() => early.abort(), 1000);
fetch('a', {signal: early.signal});
</script>
<script setup lang="ts">
const controller = new AbortController();
setTimeout(() => controller.abort(), 1000);
fetch('a', {signal: controller.signal});
const used = new AbortController();
setTimeout(() => used.abort(), 1000);
</script>
<template>
  <button @click="() => { const inner = new AbortController(); setTimeout(() => inner.abort(), 10); fetch('a', {signal: inner.signal}); }">a</button>
  <button @click="() => fetch('b', {signal: used.signal})">a</button>
</template>

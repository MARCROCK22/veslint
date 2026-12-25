<script lang="ts">
process.nextTick(() => {});
</script>
<script setup lang="ts">
const callback = () => {};
process.nextTick(callback);
setImmediate(callback);
setTimeout(callback, 0);
</script>
<template>
  <button @click="process.nextTick(callback)">{{ setImmediate(callback) }}</button>
  <button @click="() => { setTimeout(callback, 0); }">a</button>
</template>

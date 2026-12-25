<script lang="ts">
/* global setTimeout, setInterval, window */
export const a = setTimeout(() => {});
</script>
<script setup lang="ts">
const callback = () => {};
setTimeout(callback);
window.setInterval(callback);
setTimeout(callback, 0);
</script>
<template>
  <button @click="setTimeout(callback)">{{ setTimeout(callback) }}</button>
</template>

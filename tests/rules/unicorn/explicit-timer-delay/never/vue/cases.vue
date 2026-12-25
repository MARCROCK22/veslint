<script setup lang="ts">
/* global setTimeout, window */
const callback = () => {};
setTimeout(callback, 0);
window.setTimeout(callback, -0);
</script>
<template>
  <button @click="setTimeout(callback, 0)">a</button>
</template>

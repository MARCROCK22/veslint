<script lang="ts">
const child = document.createElement('a');
document.body.removeChild(child);
</script>
<script setup lang="ts">
let parent = document.body;
parent.removeChild(child);
child.parentNode!.removeChild(child);
child.parentNode?.removeChild(child);
const removed = parent.removeChild(child);
</script>
<template>
  <button @click="() => parent.removeChild(child)">a</button>
  <button @click="() => { parent.removeChild(child); }">a</button>
  <button @click="() => { child.parentNode?.removeChild(child); }">a</button>
  <p>{{ parent.removeChild(child) }}</p>
</template>

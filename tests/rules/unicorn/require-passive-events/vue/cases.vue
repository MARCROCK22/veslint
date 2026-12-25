<script lang="ts">
window.addEventListener('wheel', event => { console.log(event); });
</script>
<script setup lang="ts">
const button = document.createElement('button');
function handler(event: Event) { console.log(event); }
button.addEventListener('touchstart', handler);
button.addEventListener('touchmove', () => {}, {capture: true});
button.addEventListener('touchmove', event => { event.preventDefault(); });
</script>
<template>
  <button @click="() => { button.addEventListener('wheel', () => {}); }">a</button>
  <p>{{ button.addEventListener('wheel', () => {}, true) }}</p>
</template>

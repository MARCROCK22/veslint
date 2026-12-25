<script lang="ts">
window.addEventListener('wheel', event => { event.preventDefault(); }, {passive: true});
</script>
<script setup lang="ts">
const button = document.createElement('button');
function handler(event: Event) { event.preventDefault(); }
button.addEventListener('touchstart', handler, {passive: true});
button.addEventListener('touchmove', function (event) { event.preventDefault(); }, {passive: true});
</script>
<template>
  <button @click="() => { button.addEventListener('wheel', event => event.preventDefault(), {passive: true}); }">a</button>
  <p>{{ button.addEventListener('wheel', event => { event.preventDefault(); }, {passive: true}) }}</p>
</template>

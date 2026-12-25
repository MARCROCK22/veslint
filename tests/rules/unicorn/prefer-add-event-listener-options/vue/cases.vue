<script lang="ts">
window.addEventListener('resize', () => {}, true);
</script>
<script setup lang="ts">
const button = document.createElement('button');
button.addEventListener('click', () => {}, false);
button.removeEventListener('click', () => {}, true);
</script>
<template>
  <button @click="() => { button.addEventListener('focus', () => {}, true); }">a</button>
  <p>{{ button.addEventListener('focus', () => {}, false) }}</p>
</template>

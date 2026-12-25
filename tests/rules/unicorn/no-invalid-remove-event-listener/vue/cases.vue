<script lang="ts">
window.removeEventListener('resize', () => {});
</script>
<script setup lang="ts">
const button = document.createElement('button');
const handler = () => {};
button.removeEventListener('click', handler);
button.removeEventListener('click', handler.bind(button));
button.removeEventListener('click', function () {});
</script>
<template>
  <button @click="() => { button.removeEventListener('focus', () => {}); }">a</button>
  <p>{{ button.removeEventListener('focus', handler.bind(null)) }}</p>
</template>

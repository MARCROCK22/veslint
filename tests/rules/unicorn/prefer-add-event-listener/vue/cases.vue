<script lang="ts">
window.onresize = () => {};
document.body.onclick = null;
</script>
<script setup lang="ts">
const button = document.createElement('button');
button.onclick = () => {};
button.onclick = undefined;
window.onbeforeunload = () => 'text';
const assigned = (button.onkeydown = () => {});
</script>
<template>
  <button @click="() => { button.onclick = () => {}; }">a</button>
  <button @click="button.onclick = () => {}">a</button>
  <p>{{ (button.onkeyup = () => {}) }}</p>
</template>

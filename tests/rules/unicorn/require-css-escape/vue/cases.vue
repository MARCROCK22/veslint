<script lang="ts">
const early = 'a';
document.querySelector(`[id="${early}"]`);
</script>
<script setup lang="ts">
let element = document.body;
let id = 'a';
element.querySelectorAll(`a[id=${id}]`);
element.closest(`#${id}`);
</script>
<template>
  <button @click="() => element.matches(`[id=${id}]`)">a</button>
  <button @click="() => { element.querySelector(`[id=${CSS.escape(id)}]`); }">a</button>
  <p>{{ element.matches(`[id=${id}]`) }}</p>
</template>

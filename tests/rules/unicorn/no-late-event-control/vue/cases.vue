<script lang="ts">
async function early(event: Event) { await Promise.resolve(); event.preventDefault(); }
document.addEventListener('click', early);
</script>
<script setup lang="ts">
async function handler(event: MouseEvent) {
  event.preventDefault();
  await Promise.resolve();
  event.stopPropagation();
  setTimeout(() => event.preventDefault());
}
function* generated(event: Event) { event.preventDefault(); }
</script>
<template>
  <button @click="handler">a</button>
  <button @click="async event => { await Promise.resolve(); event.preventDefault(); }">a</button>
  <button @click="event => { setTimeout(() => event.preventDefault()); }">a</button>
  <li v-for="event in [new Event('a')]">{{ event.preventDefault() }}</li>
  <p>{{ [...generated(new Event('a'))].length }}</p>
</template>

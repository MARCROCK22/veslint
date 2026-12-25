<script lang="ts">
async function early(event: Event) { await Promise.resolve(); console.log(event.currentTarget); }
document.addEventListener('click', early);
</script>
<script setup lang="ts">
async function handler(event: MouseEvent) {
  const target = event.currentTarget;
  await Promise.resolve(target);
  console.log(event.currentTarget);
  setTimeout(() => console.log(event.currentTarget));
}
</script>
<template>
  <button @click="handler">a</button>
  <button @click="async event => { await Promise.resolve(); console.log(event.currentTarget); }">a</button>
  <button @click="event => { setTimeout(() => console.log(event.currentTarget)); }">a</button>
  <li v-for="event in [new Event('a')]">{{ event.currentTarget }}</li>
</template>

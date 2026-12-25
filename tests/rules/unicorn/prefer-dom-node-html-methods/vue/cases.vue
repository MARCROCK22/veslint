<script lang="ts">
const early = document.body.innerHTML;
document.body.innerHTML = early;
</script>
<script setup lang="ts">
let element = document.body;
const html = element.innerHTML;
element.innerHTML = html;
function read() {
  return element.innerHTML + element?.innerHTML;
}
</script>
<template>
  <button @click="() => element.innerHTML">a</button>
  <button @click="() => { element.innerHTML = 'a'; }">a</button>
  <button @click="() => { read(element.innerHTML); }">a</button>
  <p v-html="element.innerHTML">{{ element.innerHTML }}</p>
</template>

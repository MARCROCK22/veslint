<script lang="ts">
const early = document.body.innerText;
const { innerText } = document.body;
</script>
<script setup lang="ts">
let element = document.body;
let store = { innerText: 'a' };
element.innerText = early;
const { innerText: text } = element;
function read({ innerText: a }: HTMLElement) {
  return a + element?.innerText + store.innerText;
}
</script>
<template>
  <button @click="() => element.innerText">a</button>
  <button @click="() => { const { innerText } = element; read(innerText as never); }">a</button>
  <button @click="() => store.innerText">a</button>
  <p>{{ element.innerText }}</p>
</template>

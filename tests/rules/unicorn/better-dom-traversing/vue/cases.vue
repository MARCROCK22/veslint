<script lang="ts">
const first = document.body.children[0];
document.body.querySelector('a')!.querySelector('b');
let shared = document.body;
</script>
<script setup lang="ts">
let element = document.body;
element.childNodes[0];
element.parentElement!.parentElement;
function far() {
  return element.querySelector('a')!.querySelector('b')!.parentElement?.parentElement;
}
</script>
<template>
  <button @click="() => element.children[0].remove()">a</button>
  <button @click="() => element.parentElement!.parentElement!.click()">a</button>
  <button @click="() => shared.children[2]">a</button>
  <p :title="element.children[0].id">{{ element.parentElement.parentElement }}</p>
</template>

<script lang="ts">
document.body.classList.add('a b');
</script>
<script setup lang="ts">
let element = document.body;
const spaced = 'a b';
const list = element.classList;
element.classList.toggle('');
list.add(spaced);
new Set<string>().add('');
</script>
<template>
  <button @click="() => element.classList.add('a b', '')">a</button>
  <button @click="() => { list.remove(' '); }">a</button>
  <p>{{ element.classList.toggle('a b') }}</p>
</template>

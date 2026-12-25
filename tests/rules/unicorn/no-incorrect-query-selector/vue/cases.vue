<script lang="ts">
const early = document.querySelectorAll('a')[0];
const all = document.querySelectorAll('a');
if (all) early.remove();
</script>
<script setup lang="ts">
let element = document.body;
const items = element.querySelectorAll('a');
const one = element.querySelector('a');
if (!items) element.remove();
element.querySelectorAll('#a').forEach(item => item.remove());
if (one === undefined) element.remove();
</script>
<template>
  <button @click="() => element.querySelectorAll('a')[0]">a</button>
  <button @click="() => { if (items) element.remove(); }">a</button>
  <button @click="() => items ? 1 : 2">a</button>
  <button @click="() => { element.querySelectorAll('a').item(0).remove(); }">a</button>
  <p v-if="items">{{ items ? 1 : 2 }}</p>
  <p v-else-if="!items">{{ element.querySelectorAll('a')[0] }}</p>
  <p v-show="items">{{ one === undefined }}</p>
</template>

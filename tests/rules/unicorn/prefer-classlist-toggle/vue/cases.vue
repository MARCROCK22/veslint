<script lang="ts">
let element = document.body;
let condition = true;
if (condition) element.classList.add('a'); else element.classList.remove('a');
</script>
<script setup lang="ts">
if (element.classList.contains('a')) {
  element.classList.remove('a');
} else {
  element.classList.add('a');
}
element.classList[condition ? 'add' : 'remove']('a');
</script>
<template>
  <button @click="() => condition ? element.classList.add('a') : element.classList.remove('a')">a</button>
  <button @click="() => { if (condition) element.classList.remove('a'); else element.classList.add('a'); }">a</button>
  <button @click="() => element.classList[condition ? 'add' : 'remove']('a')">a</button>
  <p>{{ condition ? element.classList.add('a') : element.classList.remove('a') }}</p>
</template>

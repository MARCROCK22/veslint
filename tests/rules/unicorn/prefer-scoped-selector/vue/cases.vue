<script lang="ts">
const early = document.body.querySelector('a b');
document.querySelector('a b');
</script>
<script setup lang="ts">
let element = document.body;
const items = element.querySelectorAll('a > b');
element.querySelector('a, b c');
</script>
<template>
  <button @click="() => element.querySelector('a b')">a</button>
  <button @click="() => { element.querySelector(':scope a b'); }">a</button>
  <p>{{ element.querySelector('a b') }}</p>
</template>

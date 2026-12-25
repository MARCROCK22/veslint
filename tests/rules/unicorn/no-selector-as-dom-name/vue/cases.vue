<script lang="ts">
document.body.classList.add('.a');
</script>
<script setup lang="ts">
let element = document.body;
let name = 'a';
element.classList.toggle(`.${name}`);
const found = document.getElementById('#a');
</script>
<template>
  <button @click="() => element.classList.add('.a', '#b')">a</button>
  <button @click="() => { element.classList.remove('.a'); }">a</button>
  <p v-if="element.classList.contains('.a')">{{ element.getElementsByClassName('.a') }}</p>
</template>

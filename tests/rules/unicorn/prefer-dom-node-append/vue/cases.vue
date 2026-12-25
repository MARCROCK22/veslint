<script lang="ts">
const child = document.createElement('a');
document.body.appendChild(child);
</script>
<script setup lang="ts">
let parent = document.body;
parent.appendChild(child);
const added = parent.appendChild(child);
parent.appendChild(child).appendChild(child);
</script>
<template>
  <button @click="() => parent.appendChild(child)">a</button>
  <button @click="() => { parent.appendChild(child); }">a</button>
  <button @click="() => { parent?.appendChild(child); }">a</button>
  <p>{{ parent.appendChild(child) }}</p>
</template>

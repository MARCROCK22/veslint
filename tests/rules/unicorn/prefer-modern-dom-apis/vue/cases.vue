<script lang="ts">
const child = document.createElement('a');
document.body.insertBefore(child, null);
</script>
<script setup lang="ts">
let parent = document.body;
let other = document.createElement('b');
const none = null;
parent.replaceChild(child, other);
parent.insertBefore(child, other);
parent.insertBefore(child, none);
parent.insertBefore(child, parent.firstChild);
parent.insertAdjacentText('beforebegin', 'a');
while (parent.firstChild) parent.firstChild.remove();
</script>
<template>
  <button @click="() => parent.replaceChild(child, other)">a</button>
  <button @click="() => { parent.replaceChild(child, other); }">a</button>
  <button @click="() => { parent.insertBefore(child, null); }">a</button>
  <button @click="() => { parent.insertAdjacentElement('beforeend', child); }">a</button>
  <p>{{ parent.insertBefore(child, other) }}</p>
</template>

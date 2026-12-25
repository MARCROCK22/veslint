<script lang="ts">
const early = document.body.getAttribute('data-early');
document.body.setAttribute('data-a', 'b');
</script>
<script setup lang="ts">
let element = document.body;
element.setAttribute('data-foo-bar', 'a');
element.removeAttribute('data-foo-bar');
const has = element.hasAttribute('data-foo');
function read() {
  return element.getAttribute('data-foo');
}
</script>
<template>
  <button @click="() => element.setAttribute('data-a', 'b')">a</button>
  <button @click="() => { element.removeAttribute('data-a'); }">a</button>
  <button @click="() => element?.removeAttribute('data-a')">a</button>
  <p v-if="element.hasAttribute('data-a')">{{ element.getAttribute('data-c') }}</p>
</template>

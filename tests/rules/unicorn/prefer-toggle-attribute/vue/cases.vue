<script lang="ts">
let element = document.body;
let condition = true;
if (condition) element.setAttribute('hidden', ''); else element.removeAttribute('hidden');
</script>
<script setup lang="ts">
if (element.hasAttribute('hidden')) {
  element.removeAttribute('hidden');
} else {
  element.setAttribute('hidden', '');
}
const store = { setAttribute(a: string, b: string) {}, removeAttribute(a: string) {} };
condition ? store.setAttribute('hidden', '') : store.removeAttribute('hidden');
</script>
<template>
  <button @click="() => condition ? element.setAttribute('hidden', '') : element.removeAttribute('hidden')">a</button>
  <button @click="() => { if (condition) element.removeAttribute('a'); else element.setAttribute('a', ''); }">a</button>
  <button @click="() => { element.hasAttribute('a') ? element.removeAttribute('a') : element.setAttribute('a', ''); }">a</button>
  <p>{{ condition ? element.setAttribute('a', '') : element.removeAttribute('a') }}</p>
</template>

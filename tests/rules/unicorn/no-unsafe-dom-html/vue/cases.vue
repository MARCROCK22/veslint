<script lang="ts">
/* global document, Document */
document.body.innerHTML = 'a';
document.write('a');
</script>
<script setup lang="ts">
let element = document.body;
let html = 'a';
element.outerHTML = html;
element.insertAdjacentHTML('beforeend', html);
Document.parseHTMLUnsafe(html);
</script>
<template>
  <button @click="() => { element.innerHTML = html; }">a</button>
  <button @click="() => element.insertAdjacentHTML('beforeend', html)">a</button>
  <button @click="() => document.write(html)">a</button>
  <p v-html="html">{{ element.innerHTML }}</p>
</template>

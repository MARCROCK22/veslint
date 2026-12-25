<script lang="ts">
const early = document.getElementById('a');
</script>
<script setup lang="ts">
let element = document.body;
const items = element.getElementsByClassName('a b');
const item = document.getElementsByTagName('li')[0];
</script>
<template>
  <button @click="() => document.getElementById('a')">a</button>
  <button @click="() => { element.getElementsByTagName('li').item(0); }">a</button>
  <p>{{ element.getElementsByClassName('a') }}</p>
</template>

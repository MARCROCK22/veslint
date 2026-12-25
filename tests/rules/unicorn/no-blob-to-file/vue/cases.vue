<script lang="ts">
const blob = new Blob();
const one = new File([blob], 'a.txt');
URL.createObjectURL(one);
</script>
<script setup lang="ts">
const form = new FormData();
const two = new File([blob], 'a.txt');
form.append('a', two);
const three = new File([blob], 'a.txt');
</script>
<template>
  <button @click="() => { const file = new File([blob], 'a.txt'); URL.createObjectURL(file); }">a</button>
  <img :src="URL.createObjectURL(three)">
</template>

<script lang="ts">
/* global document, window */
export const a = () => { document.cookie = 'a=b'; };
</script>
<script setup lang="ts">
document.cookie = 'a=b';
const page = window.document;
page.cookie = 'a=b';
</script>
<template>
  <button @click="document.cookie = 'a=b'">{{ document.cookie }}</button>
</template>

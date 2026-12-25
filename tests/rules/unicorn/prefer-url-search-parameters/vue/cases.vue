<script lang="ts">
export const parse = (query: string) => query.split('&').map(pair => pair.split('='));
</script>

<script setup lang="ts">
const query = 'a=1&b=2';
const params = Object.fromEntries(query.split('&').map(pair => pair.split('=')));
</script>

<template>
  <a :title="new URLSearchParams(query.split('&').map(pair => pair.split('='))).toString()">
    {{ params }} {{ query.split('&').map(pair => pair.split('=')) }}
  </a>
</template>

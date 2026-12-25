<script lang="ts">
export const make = (input: string) => new URL(input).toString();
</script>

<script setup lang="ts">
const url = new URL('https://example.com');
const text = String(url) + String(new URL('https://example.com'));
</script>

<template>
  <a :href="new URL('https://example.com').toString()">{{ text }} {{ String(url) }} {{ url.toString() }}</a>
</template>

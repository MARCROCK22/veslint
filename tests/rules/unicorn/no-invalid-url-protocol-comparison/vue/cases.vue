<script lang="ts">
export const isSecure = (url: URL) => url.protocol === 'https';
</script>

<script setup lang="ts">
const url = new URL('https://example.com');
const known = ['https', 'http:'].includes(url.protocol);
</script>

<template>
  <a v-if="url.protocol === 'https'" :title="new Set(['https']).has(url.protocol) ? 'a' : 'b'">{{ known }} {{ url.protocol !== 'http' }}</a>
</template>

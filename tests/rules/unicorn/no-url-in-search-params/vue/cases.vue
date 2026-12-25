<script lang="ts">
export const fromHref = (url: URL) => new URLSearchParams(url.href);
</script>

<script setup lang="ts">
const url = new URL('https://example.com');
const params = new URLSearchParams(location.href);
</script>

<template>
  <a :title="new URLSearchParams('https://example.com/?a=1').get('a')">{{ params }} {{ new URLSearchParams(url.href) }}</a>
</template>

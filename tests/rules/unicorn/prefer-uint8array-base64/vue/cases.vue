<script lang="ts">
/* global atob, btoa */
declare const Buffer: any;
export const decode = (text: string) => atob(text);
</script>

<script setup lang="ts">
const bytes = new Uint8Array(3);
const encoded = bytes.toBase64().replaceAll('=', '');
const text = btoa('a');
</script>

<template>
  <p :title="bytes.toBase64().replaceAll('=', '')">{{ btoa(text) }} {{ encoded }}</p>
</template>

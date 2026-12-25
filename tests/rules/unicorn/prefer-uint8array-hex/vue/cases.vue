<script lang="ts">
export const decode = (text: string) => new Uint8Array(text.match(/.{2}/g)!.map(pair => parseInt(pair, 16)));
</script>

<script setup lang="ts">
const bytes = new Uint8Array(3);
const encoded = [...bytes].map(byte => byte.toString(16).padStart(2, '0')).join('');
</script>

<template>
  <p :title="[...bytes].map(byte => byte.toString(16).padStart(2, '0')).join('')">{{ encoded }}</p>
</template>

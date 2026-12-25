<script lang="ts">
const shared = ['a', 'é😀'];
export const isShared = (value: string) => shared.includes(value);
</script>
<script setup lang="ts">
const own: string[] = ['a'];
const isOwn = (value: string) => own.includes(value);
const inTemplate = ['a'];
const once = ['a'];
once.includes('b');
const {value} = {value: ['a']};
const isValue = (x: string) => value.includes(x) && shared.includes(x);
</script>
<template>
  <p :title="own.length">{{ isOwn('ñ') }} {{ [1].map(x => inTemplate.includes('a')) }}</p>
  <p v-for="x in 3" :key="x">{{ inTemplate.includes('b') }}</p>
</template>

<script lang="ts">
export type Pair = [first: 'ñ', string];
</script>
<script setup lang="ts">
const pair: ['😀', second: string] = ['😀', 'a'];
</script>
<template><p :title="(pair as [a: string, string])[0]">{{ pair }}</p></template>

<script lang="ts">
const queue = [1, 2, 3];
queue.shift();
const set = new Set<number>() as Set<number> & {shift(): void};
set.shift();
</script>
<script setup lang="ts">
const names: string[] = ['é'];
names.unshift('😀');
</script>
<template>
  <p :title="queue.shift()">ñ {{ queue.shift() }}</p>
  <button @click="names.unshift('a'); names.push('b');">😀</button>
</template>

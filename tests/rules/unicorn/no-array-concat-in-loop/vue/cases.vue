<script lang="ts">
let first: number[] = [];
for (const chunk of [[1], [2]]) {
	first = first.concat(chunk);
}
</script>
<script setup lang="ts">
let second: number[] = [];
for (const chunk of [[1], [2]]) second = (second.concat(chunk, first));
const one = 1;
</script>
<template>
  <p :title="second.concat(first)">ñ {{ second.concat(first) }}</p>
  <button @click="let third: number[] = []; for (const item of first) { third = third.concat(item); }">😀</button>
</template>

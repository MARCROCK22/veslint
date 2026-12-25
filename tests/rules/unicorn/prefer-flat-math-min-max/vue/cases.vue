<script lang="ts">
let a = 1, b = 2, c = 3;
const smallest = Math.min(a, Math.min(b, c));
</script>
<script setup lang="ts">
const biggest = Math.max('é😀'.length, Math.max(b, (c, a)));
function read() {
	return typeof Math.max(a, Math.max(b /* ñ */, c));
}
</script>
<template>
  <p :title="Math.min(a, Math.min(b, c))">ñ {{ Math.min(a, Math.min(b, c)) }}</p>
  <button @click="a = Math.max(a, Math.max(b, c));">😀</button>
</template>

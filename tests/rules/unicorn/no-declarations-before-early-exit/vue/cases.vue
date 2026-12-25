<script lang="ts">
declare const a: boolean;
const first = 'ñ😀';
if (a) throw new Error('a');
console.log(first);
</script>
<script setup lang="ts">
const second = 1;
if (a) throw new Error('b');
console.log(second);
const third = 1;
if (a) throw new Error('b');
function run() {
	const value = 1;
	if (second) {
		return;
	}
	console.log(value);
}
</script>
<template>
  <button @click="const value = 1; if (second) { return; } console.log(value);">{{ third }}</button>
  <button @click="() => { const value = 1; if (second) { return; } run(); console.log(value); }">ñ</button>
</template>

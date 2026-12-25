<script lang="ts">
const items = [1, 2];
for (const item of items) {
	items.push(item);
}
</script>
<script setup lang="ts">
const list = new Set([1, 2]);
function run() {
	for (const item of list) {
		list.delete(item);
		list.add(item);
		console.log('ñ😀');
		list.clear();
	}
	for (const item of items) items.pop();
}
</script>
<template>
  <button @click="for (const item of items) { items.push(item); }">😀</button>
  <button @click="() => { for (const item of list) { run(); list.add(1); } }">ñ</button>
</template>

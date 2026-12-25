<script lang="ts">
const items = [1, 2];
for (const item of items) {
	console.log(item);
	continue;
}
</script>
<script setup lang="ts">
const list = [1, 2, 3];
for (const item of list) {
	if (item) {
		console.log('ñ😀', item);
		continue;
	}
}
function run() {
	while (list.length) {
		list.pop();
		continue;
	}
}
</script>
<template>
  <button @click="for (const item of list) { console.log(item); continue; }">😀</button>
  <button @click="() => { for (const item of list) { run(); continue; } }">ñ</button>
</template>

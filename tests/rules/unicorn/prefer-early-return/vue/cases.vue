<script lang="ts">
function first(value: number) {
	if (value > 1) {
		console.log(value);
		console.log('ñ😀');
	}
}
</script>
<script setup lang="ts">
const value = Number('1');
const second = () => {
	if (value) {
		const value = 1;
		first(value);
	}
};
function third(item: number) {
	if (item) {
		first(item);
		second();
	} // comment
}
</script>
<template>
  <button @click="if (value) { second(); third(1); }">😀</button>
  <button @click="() => { if (value < 2) { second(); third(1); } }">ñ</button>
  <button @click="function () { if (value) { second(); third(1); } }">ñ</button>
</template>

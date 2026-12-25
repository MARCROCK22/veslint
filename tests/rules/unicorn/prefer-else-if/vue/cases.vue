<script lang="ts">
declare const s: string;
if (s === 'a') {
	s;
}
if (s === 'ñ😀') {
	s;
}
</script>
<script setup lang="ts">
if (s === 'c') {
	console.log(s);
}
const flag = s === 'a';
function run() {
	if (flag) {
		s;
	}
	if (!flag) {
		s;
	}
}
</script>
<template>
  <button @click="if (s === 'a') { run(); } if (s === 'b') { run(); }">😀</button>
  <button @click="() => { if (s === 'a') { run(); } if (s === 'b') { run(); } }">ñ</button>
</template>

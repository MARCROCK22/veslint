<script lang="ts">
declare function f(...values: unknown[]): number;
declare const a: boolean;
if (a) {
	throw new Error('ñ');
} else {
	f();
}
function first() {
	if (a) {
		return 1;
	} else {
		f('😀');
	}
}
</script>
<script setup lang="ts">
const value = f();
function second() {
	if (value) {
		return 1;
	} else {
		// comment
		f();
	}
}
if (value) {
	process.exit(1);
} else {
	f();
}
</script>
<template>
  <p :title="(() => { if (value) { return 'ñ'; } else { return '😀'; } })()">ñ {{ second() }}</p>
  <button @click="if (value) { return; } else { f(); }">😀</button>
  <button @click="() => { if (value) { return; } else { f(); } }">a</button>
</template>

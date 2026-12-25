<script lang="ts">
const target = {a: 1};
const first = new Proxy(target, {
	has() { return 1; },
	set() {},
});
</script>
<script setup lang="ts">
const second = new Proxy(target, {
	has: () => 'ñ😀',
	deleteProperty() {
		if (first) return true;
	},
	set() {
		process.exit(1);
	},
});
</script>
<template>
  <button @click="new Proxy(second, {has() { return 0; }, set() {}})">😀</button>
  <button @click="() => { new Proxy(second, {has: () => 0}); }">ñ</button>
  <p :title="new Proxy(second, {has() { return 0; }})">{{ new Proxy(second, {has: () => null}) }}</p>
</template>

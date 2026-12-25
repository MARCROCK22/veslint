<script lang="ts">
export default { name: 'a', data() { return { b: 1, a: { d: 1, c: 2 } }; }, computed: { z() {}, y() {} }, components: {} };
</script>

<script setup lang="ts">
const x = { b: 1, a: 2 };
defineProps({ b: String, a: { type: String, default: 'a' } });
</script>

<template>
	<p :style="{ b: 1, a: 2 }" :class="[{ d: x, c: x }]" @a="() => ({ f: 1, e: 2 })">{{ { h: 1, g: 2 } }}</p>
</template>

<script lang="ts">
let shared = 1 as number;
if (shared) {
	shared;
	shared = 2;
} else {
	shared;
	shared = 3;
}
</script>
<script setup lang="ts">
const props = defineProps<{ value: number }>();
function read() {
	if (props.value) {
		shared = 2;
		return 'é';
	} else {
		shared = 3;
		return 'é';
	}
}
if (shared) {
	shared = 2;
	read();
} else {
	shared = 3;
	read();
}
</script>
<template>
	<p>{{ read() }}</p>
</template>

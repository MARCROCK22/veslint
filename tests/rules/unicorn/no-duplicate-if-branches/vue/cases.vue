<script lang="ts">
let shared = 1 as number;
if (shared) { shared = 2; } else { shared = 2 }
</script>
<script setup lang="ts">
const props = defineProps<{ value: number }>();
function read() {
	if (props.value) { return 'é'; } else if (shared) { return 'é' } return '';
}
</script>
<template>
	<button @click="() => { if (value) { read(); } else { read(); } }">{{ read() }}</button>
</template>

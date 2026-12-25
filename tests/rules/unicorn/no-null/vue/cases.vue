<script lang="ts">
export const shared = null;
</script>

<script setup lang="ts">
import { ref } from 'vue';
const props = defineProps<{ value: string | null }>();
let é = null;
const gl = document.createElement('canvas').getContext('webgl')!;
gl.useProgram(null);
document.createAttributeNS(null, 'a');
document.body.onclick = null;
function read() { return null; }
if (props.value == null) { read(); }
document.body.id = null;
const element = ref<HTMLElement | null>(null);
</script>

<template>
	<p v-if="value == null" :title="null" @click="é = null">{{ value ?? null }}</p>
</template>

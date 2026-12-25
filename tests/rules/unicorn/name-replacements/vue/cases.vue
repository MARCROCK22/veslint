<script lang="ts">
const err = 1;
export default { name: 'ErrBtn', props: ['err'], data: () => ({ err }) };
</script>

<script setup lang="ts">
const props = defineProps<{ pwd: string }>();
const btn = 1, res = 2, src = 3, vErr = {}, e = 5, ErrBtn = {};
let el = 1;
function cb(err: number) { return err; }
console.log(src, props, res);
const goToPrev = () => {}, unusedPrev = () => {};
</script>

<template>
	<p v-err :title="btn" @click="cb(1)" ref="el">{{ btn }}{{ e }}</p>
	<ErrBtn /><err-btn /><button @click="goToPrev" />
	<p v-for="(msg, idx) in [1]" :key="idx" @click="(e) => e">{{ msg }}</p>
	<p #default="{ val }">{{ val }}</p>
	<p @click="() => { const len = 1; return len; }" :err="{ err: 1 }" />
</template>

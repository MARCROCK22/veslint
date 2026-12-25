<script lang="ts">
export default {
	methods: {
		load(promise: Promise<number>) {
			try { this.load(promise); } catch (e) { console.log(e); }
			promise.catch(e => console.log(e));
		},
	},
};
</script>

<script setup lang="ts">
const props = defineProps<{ promise: Promise<number> }>();
const error = 1;
try { console.log(props); } catch (err: unknown) { console.log(err); }
props.promise.then(() => {}, reason => console.log(reason, error));
</script>

<template>
	<button @click="promise.catch(e => $emit('failed', e))">{{ error }}</button>
	<button @click="promise.catch(error => $emit('failed', error))" :title="`${promise.then(() => 1, e => e)}`" />
	<button @click="() => { try { $emit('a') } catch (e) { $emit('b', e) } }" />
	<li v-for="e in [promise]" :key="1" @click="e.catch(e => e)">{{ e.catch((err) => err) }}</li>
</template>

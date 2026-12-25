<script lang="ts">
const _options = 1;
export default { _name: 1, data() { return { _data: this._x }; }, methods: { _method(_p: any) {} } };
</script>

<script setup lang="ts">
const _a = 1, { _b, c: c_ } = {} as any, object: any = {};
function _function(_param: any) { return object._member; }
defineProps<{ _prop: string }>();
</script>

<template>
	<p :_a="_a" @click="object._member" @b="(_event) => _event" @c="const _local = 1; _local">{{ object._member }} {{ _a }}</p>
	<p v-for="(_item, _index) in object._list" :key="_index" #default="{ _slot }">{{ _item }}{{ _slot }}</p>
</template>

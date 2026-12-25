<script lang="ts">
declare const plain: Array<{ active: boolean }>;
plain.flatMap(value => value.active ? [value] : []);
plain.flatMap(value => [value.active]);
</script>
<script setup lang="ts">
type RecordType = 'a' | 'b';
type Item = { _id: string; type?: RecordType };
declare const records: Item[];
declare const newIds: string[];
declare const flags: Array<{ active: boolean; id: string }>;
declare const condition: boolean;
declare const text: string;
const types = new Set(records.flatMap(record => newIds.includes(record._id) && record.type ? [record.type] : []));
flags.flatMap(value => value.active ? [value] : []);
flags.flatMap(value => value.active ? [value.id] : []);
flags.flatMap(value => [value.id]);
flags.flatMap(() => condition ? [text] : ['a', 'b']);
</script>
<template><p>{{ types }}{{ records.flatMap(value => [value._id]) }}</p></template>

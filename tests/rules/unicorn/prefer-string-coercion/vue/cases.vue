<script lang="ts">
declare const text: string;
export const inModule = [text.toString(), (1).toString()];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const count = 1, other_: string = 'x', list = [1], value: unknown = 1, maybe: number | undefined = count;
defineProps<{ shown: boolean }>();
const all = [count.toString(), text.toString(), list.length.toString(), list.toString(), (1).toString(), count.toString(10), maybe?.toString(), (count + 1).toString(), `${count.toString()}`, list[0].toString()];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = count.toString()) {
  use(count.toString(), text.toString(), list.length.toString(), list.toString(), (1).toString(), count.toString(10), maybe?.toString(), (count + 1).toString(), `${count.toString()}`, list[0].toString());
  return value;
}
</script>
<template>
  <p v-if="shown" :title="count.toString()" @click="use(text.toString())">{{ list.length.toString() }}</p>
  <p v-else :[`a${1}`]="list.toString()" @click="() => { read(); use((1).toString()); }">{{ use(count.toString(10)) }}</p>
  <p v-if="shown" :title="maybe?.toString()" @click="use((count + 1).toString())">{{ `${count.toString()}` }}</p>
  <p v-else :[`a${1}`]="list[0].toString()" @click="() => { read(); use(count.toString()); }">{{ use(text.toString()) }}</p>
  <p :title="count.toString()">{{ count.toString() }}</p>
  <p :title="text.toString()">{{ text.toString() }}</p>
  <p :title="list.length.toString()">{{ list.length.toString() }}</p>
  <p :title="list.toString()">{{ list.toString() }}</p>
  <p :title="(1).toString()">{{ (1).toString() }}</p>
  <p :title="count.toString(10)">{{ count.toString(10) }}</p>
  <p :title="maybe?.toString()">{{ maybe?.toString() }}</p>
  <p :title="(count + 1).toString()">{{ (count + 1).toString() }}</p>
  <p :title="`${count.toString()}`">{{ `${count.toString()}` }}</p>
  <p :title="list[0].toString()">{{ list[0].toString() }}</p>
  <p v-for="item in [list.length.toString()]" :key="String(item)" v-bind="{ a: list.toString() }" :style="{ color: (1).toString() }"></p>
  <slot v-slot="{ a = count.toString(10) }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

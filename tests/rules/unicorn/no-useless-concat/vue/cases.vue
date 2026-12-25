<script lang="ts">
export const inModule = ['a' + 'b', 'a' + ('b' as string), '$' + '{a}'];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
defineProps<{ shown: boolean }>();
const all = ['a' + 'b', name + 'a' + `b`, `${name}` + 'c', ('a' + 'b') + name, 'a' + name, 'a' + ('b' as string), '$' + '{a}'];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 'a' + 'b') {
  use('a' + 'b', name + 'a' + `b`, `${name}` + 'c', ('a' + 'b') + name, 'a' + name, 'a' + ('b' as string), '$' + '{a}');
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'a' + 'b'" @click="use(name + 'a' + `b`)">{{ `${name}` + 'c' }}</p>
  <p v-else :[`a${1}`]="('a' + 'b') + name" @click="() => { read(); use('a' + name); }">{{ use('a' + ('b' as string)) }}</p>
  <p v-if="shown" :title="'$' + '{a}'" @click="use('a' + 'b')">{{ name + 'a' + `b` }}</p>
  <p v-else :[`a${1}`]="`${name}` + 'c'" @click="() => { read(); use(('a' + 'b') + name); }">{{ use('a' + name) }}</p>
  <p :title="'a' + 'b'">{{ 'a' + 'b' }}</p>
  <p :title="name + 'a' + `b`">{{ name + 'a' + `b` }}</p>
  <p :title="`${name}` + 'c'">{{ `${name}` + 'c' }}</p>
  <p :title="('a' + 'b') + name">{{ ('a' + 'b') + name }}</p>
  <p :title="'a' + name">{{ 'a' + name }}</p>
  <p :title="'a' + ('b' as string)">{{ 'a' + ('b' as string) }}</p>
  <p :title="'$' + '{a}'">{{ '$' + '{a}' }}</p>
  <p v-for="item in ['a' + ('b' as string)]" :key="String(item)" v-bind="{ a: '$' + '{a}' }" :style="{ color: 'a' + 'b' }"></p>
  <slot v-slot="{ a = name + 'a' + `b` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

<script lang="ts">
export const inModule = [`${'a'}`, `a${1}b`, `a${/* c */ 'b'}`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x', text: string = name, count = 1, value: unknown = 1;
function tag(strings: TemplateStringsArray, ...values: unknown[]) { return strings.join(String(values)); }
defineProps<{ shown: boolean }>();
const all = [`${text}`, `${'a'}`, `a${1}b`, `${name}`, `${value}`, `${count}`, `${text}a`, (`${text}`), `a${/* c */ 'b'}`, tag`${text}`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = `${text}`) {
  use(`${text}`, `${'a'}`, `a${1}b`, `${name}`, `${value}`, `${count}`, `${text}a`, (`${text}`), `a${/* c */ 'b'}`, tag`${text}`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="`${text}`" @click="use(`${'a'}`)">{{ `a${1}b` }}</p>
  <p v-else :[`a${1}`]="`${name}`" @click="() => { read(); use(`${value}`); }">{{ use(`${count}`) }}</p>
  <p v-if="shown" :title="`${text}a`" @click="use((`${text}`))">{{ `a${/* c */ 'b'}` }}</p>
  <p v-else :[`a${1}`]="tag`${text}`" @click="() => { read(); use(`${text}`); }">{{ use(`${'a'}`) }}</p>
  <p :title="`${text}`">{{ `${text}` }}</p>
  <p :title="`${'a'}`">{{ `${'a'}` }}</p>
  <p :title="`a${1}b`">{{ `a${1}b` }}</p>
  <p :title="`${name}`">{{ `${name}` }}</p>
  <p :title="`${value}`">{{ `${value}` }}</p>
  <p :title="`${count}`">{{ `${count}` }}</p>
  <p :title="`${text}a`">{{ `${text}a` }}</p>
  <p :title="(`${text}`)">{{ (`${text}`) }}</p>
  <p :title="`a${/* c */ 'b'}`">{{ `a${/* c */ 'b'}` }}</p>
  <p :title="tag`${text}`">{{ tag`${text}` }}</p>
  <p v-for="item in [`a${1}b`]" :key="String(item)" v-bind="{ a: `${name}` }" :style="{ color: `${value}` }"></p>
  <slot v-slot="{ a = `${count}` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

<script lang="ts">
export const inModule = ['no', 'wait...', 'Unicorn', `no ${'no'}`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
function tag(strings: TemplateStringsArray, ...values: unknown[]) { return strings.join(String(values)); }
defineProps<{ shown: boolean }>();
const all = ['no', 'wait...', `a -> ${name}`, 'Unicorn', `no ${'no'}`, tag`no ${name}no`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 'no') {
  use('no', 'wait...', `a -> ${name}`, 'Unicorn', `no ${'no'}`, tag`no ${name}no`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'no'" @click="use('wait...')">{{ `a -> ${name}` }}</p>
  <p v-else :[`a${1}`]="'Unicorn'" @click="() => { read(); use(`no ${'no'}`); }">{{ use(tag`no ${name}no`) }}</p>
  <p :title="'no'">{{ 'no' }}</p>
  <p :title="'wait...'">{{ 'wait...' }}</p>
  <p :title="`a -> ${name}`">{{ `a -> ${name}` }}</p>
  <p :title="'Unicorn'">{{ 'Unicorn' }}</p>
  <p :title="`no ${'no'}`">{{ `no ${'no'}` }}</p>
  <p :title="tag`no ${name}no`">{{ tag`no ${name}no` }}</p>
  <p v-for="item in ['no']" :key="String(item)" v-bind="{ a: 'wait...' }" :style="{ color: `a -> ${name}` }"></p>
  <slot v-slot="{ a = 'Unicorn' }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

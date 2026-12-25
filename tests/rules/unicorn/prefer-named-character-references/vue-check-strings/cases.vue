<script lang="ts">
export const inModule = ['&#169;', '&copy; &#x1F929;', '&#169'];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
function tag(strings: TemplateStringsArray) { return strings.join(''); }
defineProps<{ shown: boolean }>();
const all = ['&#169;', `&#160;${name}&#xA0;`, '&copy; &#x1F929;', '&#169', tag`&#8212;`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '&#169;') {
  use('&#169;', `&#160;${name}&#xA0;`, '&copy; &#x1F929;', '&#169', tag`&#8212;`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'&#169;'" @click="use(`&#160;${name}&#xA0;`)">{{ '&copy; &#x1F929;' }}</p>
  <p v-else :[`a${1}`]="'&#169'" @click="() => { read(); use(tag`&#8212;`); }">{{ use('&#169;') }}</p>
  <p :title="'&#169;'">{{ '&#169;' }}</p>
  <p :title="`&#160;${name}&#xA0;`">{{ `&#160;${name}&#xA0;` }}</p>
  <p :title="'&copy; &#x1F929;'">{{ '&copy; &#x1F929;' }}</p>
  <p :title="'&#169'">{{ '&#169' }}</p>
  <p :title="tag`&#8212;`">{{ tag`&#8212;` }}</p>
  <p v-for="item in [`&#160;${name}&#xA0;`]" :key="String(item)" v-bind="{ a: '&copy; &#x1F929;' }" :style="{ color: '&#169' }"></p>
  <slot v-slot="{ a = tag`&#8212;` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

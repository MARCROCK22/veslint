<script lang="ts">
export const inModule = ['a \u00A0', '\u00A0', '\\u00A0 \n', `\u00A0`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
function tag(strings: TemplateStringsArray) { return strings.join(''); }
defineProps<{ shown: boolean }>();
const all = ['a \u00A0', `\xA0${name}\u{2060}`, '\u00A0', tag`\u00A0`, '\\u00A0 \n', `\u00A0`];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = 'a \u00A0') {
  use('a \u00A0', `\xA0${name}\u{2060}`, '\u00A0', tag`\u00A0`, '\\u00A0 \n', `\u00A0`);
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'a \u00A0'" @click="use(`\xA0${name}\u{2060}`)">{{ '\u00A0' }}</p>
  <p v-else :[`a${1}`]="tag`\u00A0`" @click="() => { read(); use('\\u00A0 \n'); }">{{ use(`\u00A0`) }}</p>
  <p :title="'a \u00A0'">{{ 'a \u00A0' }}</p>
  <p :title="`\xA0${name}\u{2060}`">{{ `\xA0${name}\u{2060}` }}</p>
  <p :title="'\u00A0'">{{ '\u00A0' }}</p>
  <p :title="tag`\u00A0`">{{ tag`\u00A0` }}</p>
  <p :title="'\\u00A0 \n'">{{ '\\u00A0 \n' }}</p>
  <p :title="`\u00A0`">{{ `\u00A0` }}</p>
  <p v-for="item in ['a \u00A0']" :key="String(item)" v-bind="{ a: `\xA0${name}\u{2060}` }" :style="{ color: '\u00A0' }"></p>
  <slot v-slot="{ a = tag`\u00A0` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

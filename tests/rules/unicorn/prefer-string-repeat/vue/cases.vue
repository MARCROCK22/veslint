<script lang="ts">
export const inModule = ['   ', `    `, '\t\t\t', [`   `], '  '];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
function tag(strings: TemplateStringsArray) { return strings.join(''); }
defineProps<{ shown: boolean }>();
const all = ['   ', `    `, '\t\t\t', name + '   ', [`   `], tag`   `, '  '];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = '   ') {
  use('   ', `    `, '\t\t\t', name + '   ', [`   `], tag`   `, '  ');
  return value;
}
</script>
<template>
  <p v-if="shown" :title="'   '" @click="use(`    `)">{{ '\t\t\t' }}</p>
  <p v-else :[`a${1}`]="name + '   '" @click="() => { read(); use([`   `]); }">{{ use(tag`   `) }}</p>
  <p v-if="shown" :title="'  '" @click="use('   ')">{{ `    ` }}</p>
  <p v-else :[`a${1}`]="'\t\t\t'" @click="() => { read(); use(name + '   '); }">{{ use([`   `]) }}</p>
  <p :title="'   '">{{ '   ' }}</p>
  <p :title="`    `">{{ `    ` }}</p>
  <p :title="'\t\t\t'">{{ '\t\t\t' }}</p>
  <p :title="name + '   '">{{ name + '   ' }}</p>
  <p :title="[`   `]">{{ [`   `] }}</p>
  <p :title="tag`   `">{{ tag`   ` }}</p>
  <p :title="'  '">{{ '  ' }}</p>
  <p v-for="item in [tag`   `]" :key="String(item)" v-bind="{ a: '  ' }" :style="{ color: '   ' }"></p>
  <slot v-slot="{ a = `    ` }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>

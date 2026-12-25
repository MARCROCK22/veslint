<script setup lang="ts">
const name = 'x';
function log(...values: unknown[]) { return values; }
</script>
<template>
  <span title="\u{2B24}">{{ '&#92;\u{2B24}' }}{{ `\u{2B24} &amp;` }}</span>
  <span :title="'\u{2B24}'">{{ `Click
\u{2B24}` }}</span>
  {{ 'Click \
\u{2B24}' }}
  <span :title="'&quot;\u{2B24}'" :a="'\u{2B24} &amp;'" :b="'&amp; ' + '\u{2B24}'" :c='"\u{2B24}"' :d=&#39;\u{2B24}&#39;></span>
  <span @click="log('\u{2B24}')" @focus="const a = '\u{2B24}'; let b = '\u{2B24}'; log(a, b)" @blur="() => { const c = `\u{2B24}`; log(c, '\u2060a'); }"></span>
  <span v-for="(a, i) in ['\u{2B24}']" :key="i" v-bind="{ '\u{2B24}': '\u{2B24}' }" :[`\u2060${name}`]="1">{{ a }}</span>
  <span v-if="name === '\u{2B24}'">{{ (name as '\u{2B24}') }}{{ ('\u{2B24}' as string) }}{{ log`\u{2B24}` }}</span>
  <b><template #item="{ a = '\u{2B24}' }">{{ a }}</template></b>
  <span :title="log('é😀\u{2B24}', require('\u{2B24}'), import('./\u{2B24}'), /\u{2B24}/u, '\\u2060', '\n')"></span>
  <span v-pre :title="'\u{2B24}'">{{ '\u{2B24}' }}</span>
</template>
<style>
.a { color: v-bind("'\u{2B24}'"); }
</style>

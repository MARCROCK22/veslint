<template>
  <div>
    <FooBar />
    <foo-bar />
    <fooBar />
    <foo_bar />
    <my-comp2 />
    <other-1a />
    <ns.Inner />
    <type-only />
    <TypeOnly />
    <both-kinds />
    <foo-Bar />
    <foo--bar />
  </div>
</template>
<script setup lang="ts">
import type { TypeOnly } from './a'
import FooBar from './FooBar.vue'
import { type typeOnly, MyComp2 } from './b'
import * as ns from './ns'
const other1a = {}
type BothKinds = string
const BothKinds = {}
</script>

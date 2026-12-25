<template>
  <div>
    <b v-for="typed in 5" :key="typed" />
    <b v-for="inline in 5" :key="inline" />
    <b v-for="value in 5" :key="value" />
    <b v-for="iface in 5" :key="iface" />
    <b v-for="alias in 5" :key="alias" />
    <b v-for="both in 5" :key="both" />
    <b v-for="klass in 5" :key="klass" />
    <b v-for="ns in 5" :key="ns" />
  </div>
</template>
<script setup lang="ts">
import type { typed } from './a'
import type ns from './a'
import { type inline, value } from './b'
interface iface {}
type alias = string
type both = string
const both = 1
class klass {}
</script>

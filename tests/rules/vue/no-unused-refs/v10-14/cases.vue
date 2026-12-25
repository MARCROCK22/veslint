<template>
  <div>
    <b ref="nested" />
    <b ref="aliased" />
    <b ref="byNamespace" />
    <b ref="bare" />
    <b ref="unused" />
  </div>
</template>
<script lang="ts">
import { useTemplateRef as useRef } from 'vue'
import * as Vue from 'vue'
export default {
  setup() {
    useRef('aliased')
    Vue.useTemplateRef(`byNamespace`)
    useTemplateRef('bare')
    other.useTemplateRef('unused')
  },
  mounted() {
    const { $refs: { nested } } = this
  }
}
</script>

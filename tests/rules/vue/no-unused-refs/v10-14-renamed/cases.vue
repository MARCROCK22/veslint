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
export default {
  mounted() {
    const { $refs: refs } = this
    refs.nested
  }
}
</script>

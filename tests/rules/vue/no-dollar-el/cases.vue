<template>
  <div :a="$el" @click="$el.focus()">
    {{ $el }} {{ foo.$el }} {{ foo['$el'] }} {{ foo[`$el`] }} {{ foo[$el] }} {{ this.$el }}
    <b v-for="$el in list" :key="$el">{{ $el }} {{ a.$el?.b }}</b>
    <b v-slot="{ $el: x }">{{ x }}</b>
    <b @click="({ $el }) => $el" />
  </div>
</template>
<script lang="ts">
const outside = foo.$el
export default {
  props: { $el: String },
  mounted() {
    this.$el
    this.$el.offsetHeight
    this?.$el
    this.$refs.foo.$el
    this['$el']
    this[`$el`]
    this[$el]
    const { $el } = this
    const { $el: el, ['$el']: b, [`$el`]: c, [$el]: d, a: { $el: e = 1 }, ...rest } = this
    const o = { $el: 1, ['$el']: 2 }
    ;({ $el: this.x } = this)
    function f({ $el }) {}
  }
}
</script>

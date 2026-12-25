<template lang="pug">
//- a comment of pug
// a comment
  of three lines
  <b>
div
  h1.title.big#main(:class="{ a: b }" @click="go($event)") {{ title }} and {{ more }}
  p Hello {{ name | upper }}!
  p
    | text {{ a }}
    |   more
    | é😀 {{ b }} é
  img(src="x.png", alt='y' v-if="ok && a < b")
  my-component.a(
    v-for="(item, i) in items"
    :key="item.id",
    v-model.trim="value"
    #default="{ slot }"
  )
    span(v-text='slot' disabled)
  input/
  br
  foo/
  ul: li: a(href="#") x
  .only-class
  #only-id text
  | {{ last }}
  p.
    many lines {{ x }}
    of text
  script.
    if (a) {
      b();
    }
  a(b=c d=`t` e="") #[em inner {{ y }}] after
  a(v-bind:foo.sync=`{
    a: 1,
    b: [2, 3],
  }`) z
</template>

<script lang="ts">
export default { name: 'Pug' };
</script>

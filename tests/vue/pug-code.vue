<script setup lang="ts">
const a = 1;
</script>
<template lang="pug">
- var n = 5;
-
  var list = ["Uno", "Dos"]
mixin pet(name)
  li.pet= name
ul
  +pet('cat')
  +pet('dog')(class="x")
  each val, i in [1, 2, 3]
    li= val
  else
    li none
  while n < 9
    li= n++
if user.ok
  p yes
else if user.other
  p maybe
else
  p no
case n
  when 0
    p zero
  default
    p many
block content
  p default
include ./other.pug
p= 'code'
p!= '<b>'
p #{n} and !{n}
p
  = n
:markdown-it
  # Markdown
  text
div(:a="b")&attributes(attrs)
span after
</template>

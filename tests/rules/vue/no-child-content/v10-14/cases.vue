<template>
  <div>
    <p v-html="a">text</p>
    <p v-html="a"> <b>x</b> <!-- c --> </p>
    <p v-text="a"><b><!-- inside --></b></p>
    <p v-text="a"><!-- c --></p>
    <p v-text="a">
    </p>
    <p v-html="a" />
  </div>
</template>

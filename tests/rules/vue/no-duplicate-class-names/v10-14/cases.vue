<template>
  <div>
    <p :class="{ ['a a']: x }" />
    <p :class="{ [`a a`]: x }" />
    <p :class="{ [`b ${c} b`]: x }" />
    <p :class="[{ [`d`]: x }, 'd']" />
    <p class="e" :class="{ [`e f`]: x }" />
    <p :class="{ [``]: x, '': y }" />
    <p :class="{ [`\u0061 a`]: x }" />
  </div>
</template>

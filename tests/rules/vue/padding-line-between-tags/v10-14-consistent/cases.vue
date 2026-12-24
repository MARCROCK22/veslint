<template>
  <div>
    <div v-if="a">1</div>
    <div v-else-if="b">2</div>

    <div v-else>3</div>
    <div>4</div>

    <div>5</div>
    <div v-if="c">6</div>

    <div v-if="d">7</div>
    <div v-else>8</div>
    <p>
    <b v-if="a" />

    <b v-else-if="b" />
    <b v-else />
    <b />

    <b />
    <b />
    </p>
  </div>
</template>

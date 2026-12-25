<!-- svelte-eslint-parser writes a `=` in the place of the `extends` of a type parameter of the
`generics` attribute and moves its token back to the keyword: first in its line, the rule reports
it only when its indentation is wrong. -->
<script lang="ts" generics="
    T
    extends string,
      U extends
        number,
    V
      extends Record<
    string,
      T
    >
      = Record<string, T>
">
    export let a: T;
    export let b: U;
      export let c: V;
</script>

<p>{a}{b}{c}</p>

<!-- The `extends` of a type parameter of the `generics` attribute has the `loc` of the `=` that
svelte-eslint-parser writes in its place, a column after its range: first in its line, the rule
reports it with any indentation, and its fix takes the line break before it. -->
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

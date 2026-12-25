<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
declare function dedent(strings: TemplateStringsArray): string;
  const a = dedent`
  text
      more
`;

      const b = dedent` text
  `;
a; b;
export {};
</script>

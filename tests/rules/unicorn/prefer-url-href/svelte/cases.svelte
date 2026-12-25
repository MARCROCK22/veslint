<script module lang="ts">
  export const make = (input: string) => new URL(input).toString();
</script>

<script lang="ts">
  const url = new URL('https://example.com');
  const text = String(url) + String(new URL('https://example.com'));
</script>

<a href={new URL('https://example.com').toString()}>
  {text} {String(url)} {url.toString()} {String(new URL('https://example.com'))}
</a>

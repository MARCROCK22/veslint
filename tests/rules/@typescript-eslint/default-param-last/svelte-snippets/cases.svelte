<script lang="ts">
  type Item = { a: number; b: string };
  const items: Item[] = [];
  const promise = Promise.resolve(items);
  // A function with the same parameters, which the rules of functions check.
  const inScript = (a: number = 1, b: string, c?: string | undefined, { d = undefined }: { d?: number; unread: string }, ...e: any) => [a, b, c, d, e];
</script>
{#snippet many(a: number = 1, b: string, c?: string | undefined, d: any = 2, e: boolean = true)}{a}{b}{c}{d}{e}{/snippet}
{#snippet patterns({ a }: { a: number; unread: string }, [b, , d]: [number, string, boolean] = [1, '', true], {} = {}, [] = [])}{a}{b}{d}{/snippet}
{#snippet spaces(a :number, b:string, c : boolean, ...rest: any)}{a}{b}{c}{rest}{/snippet}
{#snippet types(a: void, f: (x: number, ...y: any) => any, h: any[], g: { (x?: string | undefined): void; m(...z: any): any })}{a}{f}{g}{h}{/snippet}
{#snippet empty()}{/snippet}
{#snippet nested(a: number)}
  {#snippet inner(b: string = '', c: number)}{a}{b}{c}{((x: number = 1, y: string, ...z: any) => [x, y, z])(1, '')}{/snippet}
  {@render inner('', 1)}
{/snippet}
{#each items as { a, b: renamed }, index (a)}{a}{renamed}{index}{inScript(1, '', '', { unread: '' })}{/each}
{#each items as { a = 1, ...others }}{a}{others}{/each}
{#await promise then { length }}{length}{:catch { message }}{message}{/await}
{@render many(1, '')}{@render patterns({ a: 1, unread: '' })}{@render spaces(1, '', true)}{@render empty()}{@render nested(1)}
{@render types(undefined, (x) => x, [], (() => {}) as never)}

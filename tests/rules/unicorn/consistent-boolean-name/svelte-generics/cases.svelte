<script lang="ts" generics="T extends boolean, U, V extends boolean = true, W extends { a: boolean } = { a: true }">
	type Flag = boolean;
	type Pair<X extends boolean> = X;
	let { first, second, third, fourth, fifth, sixth, isSeventh, isEighth }: {
		first: T; second: U; third: V; fourth: W; fifth: Flag; sixth: Pair<true>; isSeventh: T; isEighth: W;
	} = $props();
	const direct: T = first;
	const either: T | undefined = first;
	const aliased: Pair<T> = first;
	const flag: Flag = fifth;
	const isDirect: T = first;
	const isObject: W = fourth;
	const maker = (): T => first;
	function given(value: T, other: Flag, isOther: U): T { return value; }
</script>

<p onclick={() => { type Local = boolean; const local: Local = true; const generic: T = first; return local && generic; }}>
	{second}{third}{sixth}{isSeventh}{isEighth}{direct}{either}{aliased}{flag}{isDirect}{isObject}{maker()}{given(first, flag, second)}
</p>

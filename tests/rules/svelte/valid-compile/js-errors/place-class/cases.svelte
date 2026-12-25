<script lang="ts">
	class Point {
		private readonly x: number = 0;
		constructor(public y: number, protected z?: string) {}
		static of(this: void, y: number): Point { return new Point(y); }
		constructor(other: string) {}
	}
</script>

<p>{Point}</p>

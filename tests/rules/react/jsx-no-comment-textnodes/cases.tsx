export const a = <div>// why</div>;
export const b = <div>/* why */</div>;
export const c = <div>{/* why */}</div>;
export const d = (
  <div>
    text
    // why
    https://example.com
  </div>
);
export const e = <a href="//a">a / b</a>;
export const f = <>/* a</>;

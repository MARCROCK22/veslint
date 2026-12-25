export const a = (
  <p>
    See
    <a href="a">this</a>
    for more
  </p>
);
export const b = (
  <p>
    See{' '}
    <a href="a">this</a>
    {' '}for more
  </p>
);
export const c = (
  <p>
    <b>one</b>two
    <div>block</div>
    three<br />
    four
    <code>five</code>, six
  </p>
);
export const d = (
  <>
    text <strong>a</strong> text
    <em>b</em>
  </>
);
export const e = (
  <p>
    ‌joined
    <b>a</b>
    ‌to the element before
    <i>b</i>&nbsp;
    entity
    <a.b>member</a.b>
    after a member
    <a:b>namespaced</a:b>
    text {1}
    expression
    <span>c</span>
    élève 𝒜
    <kbd />
  </p>
);
export const f = <label>one
  <input />{/* comment */}
  two
  <select /></label>;

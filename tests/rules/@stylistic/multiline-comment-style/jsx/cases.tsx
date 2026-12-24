declare namespace JSX { interface IntrinsicElements { [k: string]: any } interface Element {} }
declare const a: any, b: any
// one
// two
const e = (
  <div
    // attribute one
    // attribute two
    id="x"
    /* block
       in the tag */
    title={a &&
      b}
    {...a}
  >
    {/* block
        of lines */}
    {
      // line one
      // line two
    }
    text // not a comment
    // nor this


    {a
      && <b />}
    {a &&
        <b />}
    {a ? <b /> :
      <i />}



    {/* one */}
    <p>{a
    || b}</p>
  </div>
)
const f = <>
  {/*
    * bare
    */}
  {a
    ? <b />
    : null}
</>

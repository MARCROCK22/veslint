/* global Global */
const Local = () => <div />;
// Reported.
const one = <Missing a={missing} {...missing2}>{missing3}</Missing>;
const two = <Missing.Part />;
const three = <missing.part />;
const four = <Missing<Missing4> />;
const five = <Local.Part>{...missing}</Local.Part>;
// Not reported.
const six = (
  <>
    <Local missing="missing">missing</Local>
    <Global />
    <missing />
    <missing-element />
    <this.Part />
    <svg:missing />
  </>
);
export { one, two, three, four, five, six };

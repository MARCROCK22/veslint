/* Parameters that are the name of a tag. */
export {};

// tags
{ function render(Component) { return <Component />; } render("a"); render("a"); }
{ function render(Component) { return <Component.Member></Component.Member>; } render("a"); render("a"); }
{ const component = () => null; function render(Component) { return <Component />; } render(component); render(component); }

// a .tsx file
{ function format(value) { return value; } [format(1), format(1)]; }

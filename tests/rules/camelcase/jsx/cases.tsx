import { Imported_component, name_space } from './components';
const some_value = 1, some_props = {};
function Declared_component({ prop_name }: { prop_name: string }) { return <div data-x={some_value} snake_attribute={prop_name} {...some_props}>{some_value}</div>; }
const elements = [<Imported_component some_attribute="x" />, <Declared_component prop_name={undeclared_value}>text_value</Declared_component>, <Undeclared_component></Undeclared_component>, <name_space.Member_component />, <undeclared_space.member_name />, <lower_case />, <svg:some_name xlink:some_href="" />, <this.some_member />];

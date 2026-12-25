import {Badge2 as ImportedBadge2} from "./callee.js";
import {Badge5} from "./callee.js";
import Badge6 from "./default6.js";
import {Badge7} from "./callee.js";
{ function Badge1({mode = "text"}: {mode?: string}) { return null; } <Badge1 mode="text"></Badge1>; }
{ <ImportedBadge2 mode="text" />;
{ const ImportedBadge2 = ({mode = "number"}: {mode?: string}) => null; <ImportedBadge2 mode="text" />; } }
{ const Badge3 = ({mode = "text"}: {mode?: string}) => null; { type Badge3 = string; <Badge3 mode="text" />; } }
{ type Badge4 = {mode?: string}; const Badge4 = ({mode = "text"}: Badge4) => null; <Badge4 mode="text" />; }
{ <Badge5 mode="text" />; }
{ <Badge6 mode="text" />; }
{ <Badge7 mode="text" />; }
{ function Badge8({mode = "text"}: {mode?: string}) { return null; }
(Badge8 as typeof Badge8 & {defaultProps?: {mode: string}}).defaultProps = {mode: "number"};
<Badge8 mode="text" />; }
{ function Badge9({mode = "text"}: {mode: string}) { return null; } <Badge9 mode="text" />; }
{ type Props10 = {mode?: "text"; format: (value: string) => void} | {mode?: "number"; format: (value: number) => void};
function Badge10({mode = "text"}: Props10) { return null; }
<Badge10 mode="text" format={value => { const copy: string = value; }} />; }
{ function Badge11<T>({mode = "text"}: {mode?: string; value?: T}) { return null; } <Badge11<number> mode="text" />; }
{ const Badge12 = (({mode = "text"}: {mode?: string}) => null) as <T>(props: {mode?: T; format: (value: T) => void}) => null; <Badge12<string> mode="text" format={value => { const copy: string = value; }} />; }
{ const Badge13 = (({mode = "text"}: {mode?: string}) => null) as <T>(props: {mode?: T; format: (value: T) => void}) => null; <Badge13 mode="text" format={value => { const copy: string = value; }} />; }
{ function Badge14<T, Value = string>({mode = "text"}: {mode?: string; first?: T; second?: Value}) { return null; } <Badge14<number> mode="text" />; }
{ type Numeric15 = {mode?: "number"; format: (value: number) => void};
type Text15 = {mode?: "text"; format: (value: string) => void};
const Badge15: {(props: Numeric15): null; (props: Text15): null} = ({mode = "text"}: Numeric15 | Text15) => null;
<Badge15 mode="text" format={value => { const copy: string = value; }} />; }
{ type Numeric16 = {mode?: "number"; format: (value: number) => void};
type Text16 = {mode?: "text"; format: (value: string) => void};
type BadgeComponent16 = { (props: Numeric16 | Text16): null; new (props: Numeric16): {}; new (props: Text16): {}; };
const Badge16 = (({mode = "text"}: Numeric16 | Text16) => null) as BadgeComponent16;
<Badge16 mode="text" format={value => { const copy: string = value; }} />; }

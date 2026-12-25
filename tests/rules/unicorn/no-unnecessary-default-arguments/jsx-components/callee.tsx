export function Badge2({mode = "text"}: {mode?: string}) { return null; }
export interface Badge5 {mode?: string} export const Badge5 = ({mode = "text"}: Badge5) => null;
export function Badge7({mode = "text"}: {mode?: string}) { return null; } Badge7.defaultProps = {mode: "number"};

// Not reported: the ignored names.
function ignored(state: any, ñandú: any, draft: any, draftState: any, countÑ: any) {
  state.x = 1;
  ñandú.x = 1;
  draft.x = 1;
  draftState.x++;
  delete countÑ.x;
}
// Reported: other names, and the parameter itself.
function reported(states: any, aDraft: any, state: any, draft: any) {
  states.x = 1;
  aDraft.x = 1;
  state = 1;
  draft = 1;
}
export { ignored, reported };

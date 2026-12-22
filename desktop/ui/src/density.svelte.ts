// How many of the screen's pixels one of the interface's is. It changes under the window: one taken to another screen, or the
// desktop's scale. What draws its own pixels reads it here, and draws them again.
let now = $state(globalThis.devicePixelRatio || 1);

function watch() {
  const here = globalThis.matchMedia?.(`(resolution: ${globalThis.devicePixelRatio}dppx)`);
  here?.addEventListener?.("change", () => { now = globalThis.devicePixelRatio || 1; watch(); }, { once: true });
}
watch();

export const density = () => Math.max(1, now);

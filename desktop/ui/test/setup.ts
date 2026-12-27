// jsdom has no animations: what comes or goes ends at once.
Element.prototype.animate ??= () => {
  const animation = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0, startTime: 0, effect: null };
  queueMicrotask(() => animation.onfinish?.());
  return animation as unknown as Animation;
};
Element.prototype.getAnimations ??= () => [];
// Nor has it a layout: the code editor asks where its text is.
Range.prototype.getClientRects ??= () => [] as unknown as DOMRectList;
Range.prototype.getBoundingClientRect ??= () => new DOMRect();

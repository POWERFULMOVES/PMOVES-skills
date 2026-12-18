---
name: a11y-react-testing
description: "Use when writing or repairing accessibility tests for React/Next.js components with Radix UI, Testing Library, and jest-axe — especially focus-order verification, composite widgets (tabs/sliders), and axe rule exclusions for deliberate ARIA patterns."
---

# a11y-react-testing — React accessibility testing patterns

Battle-tested patterns from repairing 82 suite tests across a Next.js + Radix + Recharts app (PMOVES-ToKenism-Multi, PRs #66/#67/#72).

## Focus-order verification: ordered reachability, bounded at the target

Strict 1:1 `user.tab()` press counting is brittle with composite widgets — Radix Tabs renders a `tablist` container with `tabindex=0` AND roving-tabindex triggers, so exact press positions shift. Verify **ordered reachability without wrapping**: snapshot the tabbable elements once, then bound traversal at the next expected stop's position in that snapshot. A fixed press budget (e.g. "up to 6 tabs") can wrap around a short page, letting an out-of-order sequence (`A, C, B`) satisfy expectations `A, B, C`.

```typescript
const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex], [contenteditable]:not([contenteditable="false"])';

// jsdom reports tabIndex -1 for contenteditable elements, but browsers and
// user-event Tab to them, so count them as tabindex 0 unless the author set -1.
const tabIndexOf = (el: HTMLElement) =>
  el.matches('[contenteditable]:not([contenteditable="false"])') && !el.hasAttribute('tabindex')
    ? 0
    : el.tabIndex;

// Hidden by attribute, inert, or by CSS on the element or any ancestor
// (e.g. Tailwind `data-[state=inactive]:hidden` sets display:none).
const isHidden = (el: HTMLElement) => {
  if (el.closest('[hidden], [inert]')) return true;
  for (let node: HTMLElement | null = el; node; node = node.parentElement) {
    const style = getComputedStyle(node);
    if (style.display === 'none' || style.visibility === 'hidden') return true;
  }
  return false;
};

// Keyboard order, not DOM order: positive tabindex first (ascending, ties in
// DOM order), then tabindex 0 in DOM order. Hidden, inert and tabindex=-1
// elements are not stops. Tablists and panels with tabindex>=0 ARE stops.
const tabbableOrder = (direction: 'forward' | 'back') => {
  const stops = Array.from(document.querySelectorAll<HTMLElement>(FOCUSABLE)).filter(
    (el) => tabIndexOf(el) >= 0 && !isHidden(el),
  );
  const order = [
    ...stops.filter((el) => tabIndexOf(el) > 0).sort((a, b) => tabIndexOf(a) - tabIndexOf(b)),
    ...stops.filter((el) => tabIndexOf(el) === 0),
  ];
  return direction === 'back' ? order.reverse() : order;
};

const advance = async (expected: HTMLElement, direction: 'forward' | 'back') => {
  if (document.activeElement === expected) return true; // pass may start on its target
  const order = tabbableOrder(direction);
  const target = order.indexOf(expected);
  if (target < 0) return false; // the target can never take Tab focus
  let cursor = order.indexOf(document.activeElement as HTMLElement); // -1 = body or a non-stop
  if (cursor >= target) return false; // already past the target: do not wrap
  // Hard bound: one lap of the page. An unreachable target fails instead of spinning.
  for (let press = 0; press <= order.length; press++) {
    await user.tab({ shift: direction === 'back' });
    if (document.activeElement === expected) return true;
    const next = order.indexOf(document.activeElement as HTMLElement);
    if (next < 0 || next <= cursor || next >= target) return false; // left the order, wrapped, or passed it
    cursor = next;
  }
  return false;
};
```

Composite-widget rules (WAI-ARIA):
- A `tablist` or `tabpanel` with `tabindex>=0` is a real focus stop (Radix gives `TabsContent` `tabIndex=0`), so keep it in the order; otherwise the walk cannot find its start or target
- Tab triggers legally hold focus via roving tabindex — accept a tab trigger holding focus at any step, but keep the expected stops ordered and never wrap past the document end
- A pass may START with focus on its target (e.g. reverse pass begins where forward ended) — check before pressing

## jsdom environment gotchas

- `document.documentElement.lang` is unset — set `document.documentElement.lang = 'en'` in `jest.setup.js` if any test asserts it
- Recharts/ResponsiveContainer needs a `ResizeObserver` mock whose callback receives `[{ contentRect: { width, height } }]` — an empty-args callback crashes consumers reading `entries[0].contentRect`
- Remove any broken `observe` wrapper that passes raw `arguments` to the original method
- `.next/standalone` build output causes jest-haste-map naming collisions — add `modulePathIgnorePatterns: ['<rootDir>/.next/standalone']`

## axe rule exclusions for deliberate patterns

`aria-allowed-role` rejects `role="slider"` on text/number inputs, and that violation is real: the ARIA-in-HTML role mappings do not permit `slider` on text inputs, and `<input type="number">` already carries native `spinbutton` semantics. Implementing slider-like keyboard behavior does not make the role valid. Fix the widget markup instead — use `<input type="range">`, or a permitted focusable element with `role="slider"` and `aria-valuemin`/`aria-valuemax`/`aria-valuenow` — rather than suppressing `aria-allowed-role`.

For genuinely deliberate, valid patterns, exclude per-call with merge semantics, never clobber existing rules:

```typescript
await axe(container, {
  rules: {
    region: { enabled: false },
    'color-contrast': { enabled: true },
  },
});
```

When a harness exposes `excludedRules` options, MERGE caller exclusions with defaults — replacement silently re-enables defaults (a real review catch).

Never add a second positional object: `axe(el, {rules}, {options})` — jest-axe ignores the third argument and the first object's original options are lost.

## Radix UI in jsdom

- Sliders don't respond to `user.keyboard()` — dispatch `fireEvent.keyDown(slider, { key: 'ArrowRight' })` and assert `onValueChange` calls
- Horizontal sliders only step on Left/Right; Up/Down are vertical-slider keys
- `TabsContent` renders with `tabIndex=0` (a real focus stop) — account for it in focus walks or disable
- Inactive tab panels unmount by default. `forceMount` keeps them mounted and does NOT hide them (Radix Tabs 1.1.x leaves `hidden=false`), so their contents stay visible and focusable. If an inactive panel must not be seen or reached, hide it yourself and add a test that its button is not in `tabbableOrder()`. Prefer `hidden={value !== active}`: jsdom does not load Tailwind's stylesheet, so a class like `data-[state=inactive]:hidden` hides the panel in the browser but not in the test
- Multiple renders of components containing `ModelExplanation` produce duplicate tablists — scope queries with `within(screen.getByRole('form'))` and recurse: `within(within(form).getByRole('tablist')).getByRole('tab', ...)`

## Test-fixture requirements

- Heading-role assertions need a real heading — shadcn `CardTitle` renders a plain `div`; add `role="heading"` (or fix the fixture, not the query)
- `getByRole('img')` expectations break when components migrate to `role="figure"` (correct for charts — keeps descendants AT-accessible)
- After form-scoped fixes, re-check sibling suites that render the same component bare — unscoped queries hit duplicates first

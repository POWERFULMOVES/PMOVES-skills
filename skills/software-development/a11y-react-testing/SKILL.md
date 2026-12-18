---
name: a11y-react-testing
description: "Use when writing or repairing accessibility tests for React/Next.js components with Radix UI, Testing Library, and jest-axe — especially focus-order verification, composite widgets (tabs/sliders), and axe rule exclusions for deliberate ARIA patterns."
---

# a11y-react-testing — React accessibility testing patterns

Battle-tested patterns from repairing 82 suite tests across a Next.js + Radix + Recharts app (PMOVES-ToKenism-Multi, PRs #66/#67/#72).

## Focus-order verification: ordered reachability, bounded at the target

Strict 1:1 `user.tab()` press counting is brittle with composite widgets — Radix Tabs renders a `tablist` container with `tabindex=0` AND roving-tabindex triggers, so exact press positions shift. Verify **ordered reachability without wrapping**: snapshot the tabbable elements once, then bound traversal at the next expected stop's position in that snapshot. A fixed press budget (e.g. "up to 6 tabs") can wrap around a short page, letting an out-of-order sequence (`A, C, B`) satisfy expectations `A, B, C`.

```typescript
const tabbableOrder = (direction: 'forward' | 'back') => {
  const order = Array.from(
    document.querySelectorAll<HTMLElement>(
      'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])',
    ),
  ).filter((el) => !['tablist', 'tabpanel'].includes(el.getAttribute('role') ?? ''));
  return direction === 'back' ? order.reverse() : order;
};

const advance = async (expected: HTMLElement, direction: 'forward' | 'back') => {
  if (document.activeElement === expected) return true; // pass may start on its target
  const order = tabbableOrder(direction);
  const target = order.indexOf(expected);
  if (target < 0) return false;
  let cursor = order.indexOf(document.activeElement as HTMLElement);
  if (cursor >= target) return false; // already past the target — do not wrap
  const start = document.activeElement;
  while (cursor < target || cursor < 0) {
    await user.tab({ shift: direction === 'back' });
    if (document.activeElement === expected) return true;
    if (document.activeElement === start) return false; // wrapped around the page
    const next = order.indexOf(document.activeElement as HTMLElement);
    if (next >= target) return false; // passed the target
    cursor = next;
  }
  return false;
};
```

Composite-widget rules (WAI-ARIA):
- `tablist` containers and `tabpanel` surfaces delegate focus — exclude from candidates (`querySelectorAll` filter on role)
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
- Inactive tab panels unmount by default; `forceMount` keeps them in DOM but `hidden` — queries still find them, focus walk skips them correctly
- Multiple renders of components containing `ModelExplanation` produce duplicate tablists — scope queries with `within(screen.getByRole('form'))` and recurse: `within(within(form).getByRole('tablist')).getByRole('tab', ...)`

## Test-fixture requirements

- Heading-role assertions need a real heading — shadcn `CardTitle` renders a plain `div`; add `role="heading"` (or fix the fixture, not the query)
- `getByRole('img')` expectations break when components migrate to `role="figure"` (correct for charts — keeps descendants AT-accessible)
- After form-scoped fixes, re-check sibling suites that render the same component bare — unscoped queries hit duplicates first

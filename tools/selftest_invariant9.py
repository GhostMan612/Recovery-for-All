"""Self-test for invariant 9's paired-foreground check.

A gate that cannot fail is worse than no gate. The window pass of invariant 9
once required a DOUBLE dot after `colorScheme` in SCHEME_PANEL
(`colorScheme\\.\\.(?:surface|...)`), which never occurs in real code, so the
pass could only ever fire via its APP_ACCENT_FILL branch -- and a
`Colors.black` border on a `colorScheme.primary` dot shipped straight past it
(the D4 notification dot, fixed in code in PR #100 while the gate stayed
blind). The first case below is that exact shipped shape, restored; if this
self-test ever goes green on it, the pattern has regressed and the gate is
blind again.

Unlike invariant 7's self-test, this one does NOT duplicate the regex: it
imports `check_paired_foreground` from `verify_invariants` and runs the real
gate code over synthetic snippets, so a pattern change in the gate is tested,
not a copy of it. The negative controls matter as much as the positives: a
rule that flags everything would pass every "should fail" case above while
being useless.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

sys.path.insert(0, str(ROOT / "tools"))
from verify_invariants import check_paired_foreground, strip_comments  # noqa: E402

# (case name, source, should_be_flagged)
CASES = []


def case(name, source, expected):
    CASES.append((name, source, expected))


# --- the real file this PR fixed must pass ----------------------------------
OVERLAY = (ROOT / "lib" / "widgets" / "companion_guide_overlay.dart").read_text(
    encoding="utf-8"
)
case("unmodified repo file (companion_guide_overlay.dart)", OVERLAY, False)

# --- the shipped bug, restored verbatim from pre-D4 -------------------------
# Pre-D4 companion_guide_overlay.dart, notification dot: a `primary` fill with
# a `Colors.black` border two lines below it. The window pass exists for
# exactly this shape -- the two colours are in *different* constructs with no
# shared parentheses, so only proximity can pair them. With the double-dot
# pattern this went clean; it must be CAUGHT.
case(
    "the D4 missed shape: Colors.black border on a primary dot",
    """          if (_currentStepIndex < (_currentTutorial?.steps.length ?? 1) - 1)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black, width: 2),
                ),
              ),
            ),
""",
    True,
)

# --- the other worst shape: white text on a surfaceContainer panel ----------
case(
    "Colors.white text on a surfaceContainer panel (window pass)",
    """              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                tutorial.title,
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
""",
    True,
)

# --- the bare-local shape: `final colorScheme = Theme.of(...).colorScheme` --
# Several screens use a bare `colorScheme.<role>` local instead of the full
# `Theme.of(context).colorScheme.<role>` form. Both are the same panel, so
# both must match; a pattern that only knows the full form is blind to the
# local one.
case(
    "bare colorScheme local: Colors.black icon on a surfaceContainer panel",
    """        final colorScheme = Theme.of(context).colorScheme;
        return Container(
          color: colorScheme.surfaceContainer,
          child: Icon(Icons.close, color: Colors.black),
        );
""",
    True,
)

# --- statement pass regression pin: styleFrom, both properties together -----
# This never went through SCHEME_PANEL, so it was caught even while the
# window pass was blind. Pin it so the check_paired_foreground refactor
# cannot silently drop the statement pass.
case(
    "styleFrom foregroundColor white on scheme primary (statement pass)",
    """      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
""",
    True,
)

# A `side:` pairing is covered ONLY by the statement pass: the window pass
# checks SCHEME_PANEL and APP_ACCENT_FILL, neither of which sees a BorderSide.
# This is the splash_screen dangerSoft / Colors.white shape from the header
# comment in verify_invariants.py.
case(
    "styleFrom side BorderSide dangerSoft + white foreground (statement pass)",
    """      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: AppColors.dangerSoft, width: 2),
      ),
""",
    True,
)

# --- Colors.grey[...] (recon2 hygiene pass, Dec 2026) -----------------------
# The gate was blind to grey: the window pass only knew white/black, so a
# `Colors.grey[500]` description on a scheme panel shipped in
# onboarding_screen.dart. Grey is the same defect in a quieter shade — a
# mid-grey text is unreadable against a light panel in one brightness just
# like white is. Both passes cover it now.
case(
    "Colors.grey[500] text near a colorScheme panel (window pass)",
    """          Text('Your Compass',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            'Choose 3 to 10 core values. These shape your coach.',
            style: TextStyle(color: Colors.grey[500], fontSize: 16),
          ),
""",
    True,
)

case(
    "styleFrom foregroundColor grey on scheme primary (statement pass)",
    """      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.grey[500],
      ),
""",
    True,
)

# --- negative controls -------------------------------------------------------
case(
    "fixed form: onSurface text on the same panel",
    """              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                tutorial.title,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                ),
              ),
""",
    False,
)

case(
    "fixed form: onPrimary dot border, no hardcoded colour at all",
    """                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.onPrimary,
                    width: 2,
                  ),
                ),
""",
    False,
)

# A white icon with no scheme panel nearby is a legitimate constant, not a
# tone mismatch -- an avatar glyph, a canvas mark, a scrim. The gate pairs;
# it does not ban the colour.
case(
    "Colors.white icon with no scheme panel nearby",
    """      body: Center(
        child: Icon(Icons.star, color: Colors.white, size: 48),
      ),
""",
    False,
)

case(
    "Colors.grey icon with no scheme panel nearby",
    """      body: Center(
        child: Icon(Icons.star, color: Colors.grey[400], size: 48),
      ),
""",
    False,
)

case(
    "fixed form: onboarding description uses onSurfaceVariant, not grey",
    """          Text(
            'Choose 3 to 10 core values. These shape your coach.',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 16),
          ),
""",
    False,
)

# The documented intentional non-flag: a raw colour inside a CustomPainter is
# a constant on a canvas, not a tone mismatch -- as long as no scheme panel
# sits within the window, it stays clean.
case(
    "raw colour inside a CustomPainter",
    """class _TrialMonsterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(hood, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawCircle(center, 4, Paint()..color = Colors.white.withValues(alpha: 0.07));
  }
}
""",
    False,
)

# --- negative control: the sheet false positive -----------------------------
# The whole outer call's argument list joins unrelated widgets: a bottom
# sheet's scheme background and a nested button's hardcoded foreground 59
# lines apart are NOT a pairing -- and here the white is explicitly correct
# (AppColors.brandZoom is brightness-independent, ~5.4:1, see the comment in
# meeting_map_screen.dart). The statement pass must not fire on it, and the
# window pass must not either: the panel is more than 12 lines away.
case(
    "sheet background + nested Zoom button are NOT a pair",
    """    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandZoom,
                    foregroundColor: Colors.white),
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Join on Zoom'),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
""",
    False,
)

# --- negative control: comments alone must not satisfy the gate -------------
# If stripping every code line but keeping the prose passed, the rule would
# be matching a comment rather than the behaviour -- the L32 failure mode.
case(
    "comments only, no code",
    """                  // onPrimary, not Colors.black: the dot is a primary fill,
                  // `onSurface`, not Colors.white. The panel is
                  // `surfaceContainer`, which is near-white in light mode.
""",
    False,
)

# Shapes the check CANNOT catch, listed so the boundary is explicit rather
# than accidental. A fill declared more than 12 lines from its text still
# slips past -- that is the documented known gap in AGENTS.md, and widening
# the window would start pairing unrelated rows (a gate that cries wolf gets
# ignored). Do not "fix" the window to close it.
KNOWN_GAPS = [
    (
        "panel more than 12 lines from its text",
        """              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                  Text('late', style: TextStyle(color: Colors.white)),
                ],
              ),
""",
    ),
]

failed = 0
for name, source, expected in CASES:
    hits = check_paired_foreground(strip_comments(source))
    ok = bool(hits) == expected
    if not ok:
        failed += 1
    print("%-8s %-6s %s" % ("CAUGHT" if hits else "clean", "ok" if ok else "WRONG", name))
    if hits and not ok:
        for h in hits:
            print("           -> %s" % h)

for name, source in KNOWN_GAPS:
    hits = check_paired_foreground(strip_comments(source))
    if hits:
        failed += 1
        print("%-8s %-6s %s" % ("CAUGHT", "WRONG", name))
    else:
        print(
            "%-8s %-6s %s   <- known gap, not covered by this check"
            % ("clean", "gap", name)
        )

print()
print("Note: %d known gap(s) above are NOT covered by this check. Do not" % len(KNOWN_GAPS))
print("      widen the +-12-line window to close them -- that pairs unrelated")
print("      rows and the gate starts crying wolf, which is how the original")
print("      per-line check shipped four unreadable pairings.")
print()
if failed:
    print("FAIL: %d case(s) misclassified" % failed)
    sys.exit(1)
print("PASS: invariant 9 check discriminates all %d cases" % len(CASES))

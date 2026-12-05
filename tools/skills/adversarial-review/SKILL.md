---
name: adversarial-review
description: Run three independent editorial reviews to pressure-test a feature, improvement, bug fix, or other deliverable. Use for adversarial reviewer feedback, an editorial review panel, or iterative review and improvement.
---

# Adversarial Review

Run three review-and-improve rounds by default, counting the first panel as round one. Honor a requested round count. When the request is for feedback only, run one panel pass by default and leave the target untouched.

## The panel

Use three separate subagents. These perspectives are inspired by the publications and represent simulated reviews.

- **IGN.** Take the perspective of a mainstream player or user. Try the normal journey and judge discoverability, interaction, pacing, responsiveness, and polish.
- **Famitsu.** Take the perspective of a systems-minded player or specialist. Probe the mechanics or underlying rules, depth, consistency, edge cases, and how the change fits the rest of the product.
- **The Guardian.** Take the perspective of a general reader and people affected by the work. Look at accessibility, language, audience assumptions, trust, and consequences beyond the happy path.

For work outside games, apply the same lenses to the intended user, the domain specialist, and the wider audience. For example, on a technical guide the reviewers can try the first-use instructions, check the technical claims and edge cases, and assess whether readers with different backgrounds can follow it.

## Each round

1. **Brief the panel.** Give each reviewer the same current revision, intended outcome, audience, scope, and relevant project or platform constraints. Identify the normal entry points and available test data or evidence. Assign one lens per reviewer and dispatch all three before reading their findings when capacity allows. Keep them independent within the round and have them leave the reviewed artifacts untouched. Use isolated data or environments for checks that create or change state.
2. **Collect evidence.** Ask each reviewer for the most consequential findings, with severity, user impact, a location or reproduction steps, expected and observed behavior, and a suggested direction. Ask what they actually tried and what they could not verify. For a bug fix, revisit the original failure and a nearby regression path. For a feature, start with the normal user workflow when it is available. Label inspection-only findings and hypotheses accordingly. A reviewer can return no findings.
3. **Decide and act.** Wait for the panel before synthesizing. Verify material findings, merge duplicates, and use the evidence and user impact to resolve disagreements. Apply justified fixes when the task authorizes edits. Keep broader suggestions in the report. Run focused checks after edits, including after the last round, and carry the revised target into the next panel. Ask reviewers to revisit affected scenarios and probe remaining risks. When no edits are warranted, use any remaining rounds to examine relevant scenarios the panel has not covered yet.

Reuse reviewers in later rounds when practical. If capacity is limited, run the panel in batches with the same revision and independent briefs. If a reviewer or a test environment is unavailable, complete the work that is possible and report the resulting coverage. End the loop at the requested round count or when further review has no meaningful new scenario to examine, and state why if it ended early.

## Report

Summarize what the panel found, what changed and why, the checks and their results, and material issues or disagreements that remain. Attribute distinct findings to their lenses. State how many rounds ran and identify any limits on independent review or hands-on verification.

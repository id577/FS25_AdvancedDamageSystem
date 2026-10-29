@AGENTS.md

When changing mechanics, check the accuracy of related UI tooltips and `ADS_Tutorial` hints, including their localization keys, and proactively propose updates to outdated explanations as required by the "Data and Verification" rules in AGENTS.md.

Follow the "Timers and Runtime Performance" rules in AGENTS.md when developing or extending this mod. Reuse the existing staggered 250 ms vehicle simulation, the three state snapshot timers and the separate specialization timer for active effects. Avoid per-frame calculations whenever periodic updates, cached results or event-driven invalidation preserve the required behavior; document any necessary per-frame calculation next to its implementation.

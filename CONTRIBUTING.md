# Contributing to Advanced Damage System

You can help ADS by reproducing a bug, testing a fix, translating the interface, sharing balance observations, creating assets, or writing code. First-time contributors are welcome, including players who use AI tools without prior programming experience.

## Find or claim a task

1. Browse [open issues](https://github.com/id577/FS25_AdvancedDamageSystem/issues) and look for [help wanted](https://github.com/id577/FS25_AdvancedDamageSystem/issues?q=is%3Aissue+is%3Aopen+label%3A%22help+wanted%22). Read the request to see whether it calls for code, testing, or feedback. **Approved** on the board means the maintainer has accepted the proposal. Look for `help wanted` to see which tasks are available to claim.
2. Before claiming an implementation task, check the assignee, recent comments, and linked pull requests. If someone is working on it, offer to help them.
3. If the task is free, leave a comment such as “I'll take this one and test it in single-player.” You can usually start right away. **If a complex task asks for a plan first, wait for the maintainer to approve your approach before coding.** For staged work, check whether each stage needs approval. The maintainer assigns the issue and removes `help wanted` and `good first issue` once someone takes the task. When work begins, the maintainer moves the card to **In Progress**. If it becomes available again, the maintainer will restore the appropriate labels.

For an existing issue without `help wanted`, ask the maintainer before taking it on. Anyone can share useful test results or feedback without claiming an issue.

There are no fixed deadlines. Post occasional updates on longer tasks. After **14 days without activity**, the maintainer may ask for an update. If there is no reply within **7 days of that message**, the maintainer may make the task available again. If you need to step away, just leave a comment so someone else can pick it up.

## Task lifecycle

Follow the [Development Board](https://github.com/users/id577/projects/1/views/1) to see where work stands. The maintainer updates the status as the issue progresses.

| Status | What happens here |
| --- | --- |
| Backlog | The maintainer evaluates a report or proposal. Share missing details, reproduction steps, or design feedback here. |
| Approved | The maintainer has agreed to the work. Implementation has yet to start, even if someone has volunteered. |
| In Progress | Someone is actively working on the agreed change, including revisions after review or testing. |
| Review | The change is ready for code review. Address requested changes in the same pull request. |
| Testing | A change is available to verify. Specify the build or branch, steps, and expected result. Add `needs testing` when inviting community testers. |
| Done | The maintainer accepts the result after the relevant checks and closes the issue. Release dates are tracked separately. |

A draft pull request can stay **In Progress** until the author requests review. If a change needs more work, return it to **In Progress**. Keep the issue open while verification is pending, even if the pull request has merged. For staged features, track each stage in a sub-issue and keep the parent open until the agreed scope is complete.

**Priority** tells contributors how urgently the maintainer wants to address an issue. **Critical** covers risks such as lost saves or game-breaking failures. **High** indicates major disruption to gameplay. **Normal** is the usual priority, including when the field is blank. **Low** covers minor issues and optional improvements.

## Issue labels

Start with [first contributions](https://github.com/id577/FS25_AdvancedDamageSystem/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22) or [changes to test](https://github.com/id577/FS25_AdvancedDamageSystem/issues?q=is%3Aissue+is%3Aopen+label%3A%22needs+testing%22). The [label directory](https://github.com/id577/FS25_AdvancedDamageSystem/labels) describes each label. Most issues only need a few.

GitHub's **Type** field identifies the work. Use **Bug** for a confirmed defect, **Feature** for new functionality or an improvement, and **Task** for a specific piece of work. Questions and early discussions can leave Type blank. For an unconfirmed report, use the `unconfirmed bug` label. Once confirmed, remove that label and set Type to **Bug**.

| Group | Labels and meaning |
| --- | --- |
| Category | Use `question`, `documentation`, or `translation` as appropriate. Use `tracking` for a central issue that collects related reports or tasks. |
| Discussion and pauses | `discussion` invites input on an open question. Remove it once the decision is made. `on hold` marks work deliberately paused. |
| Investigation and testing | `needs info` asks for details such as logs or a save. `needs reproduction` asks for reliable steps to trigger a problem. `needs testing` invites anyone to test a change. If only the original reporter needs to confirm a fix, ask them in a comment. |
| Participation | `help wanted` marks available work. `good first issue` highlights a beginner-friendly task within that set. `feedback wanted` invites observations or opinions from multiple players. |
| Area | `balance`, `compatibility`, `multiplayer`, `simulation`, `ui`, `gameplay`, `3d assets`, `audio`, `performance`, `vehicle catalog` |
| Closure | `duplicate` points to an existing report. `invalid` covers invalid or out-of-scope reports. `wontfix` records a decision to decline a change. `not a bug` means the behavior is intentional. |

## Bring your own idea

Search for an existing discussion first. For a new proposal, describe the problem players face, the behavior you want, and how someone could verify it in the game.

| You can open a pull request directly | Discuss the change with the maintainer first |
| --- | --- |
| Clear bug fixes, minor visual corrections, documentation, tests, translations, and new languages | New mechanics, changes to gameplay or balance, new tools or equipment, and substantial interface changes |
| Vehicle data corrections backed by references and optimizations that preserve behavior | Architectural refactors, new dependencies or mod integrations, and changes to save formats or the network protocol |

If a change crosses both columns, discuss it first. You can still submit an experiment without prior agreement, but the maintainer may decline it even if it works. A draft pull request is a good way to get early feedback on unfinished or untested work.

## Work on a change

Follow the [development guide](DEVELOPMENT.md) for setup, copyable AI prompts, ADS console commands, and a walkthrough of your first pull request.

- Fork the repository, create a branch from the latest upstream `dev`, and target **`id577/FS25_AdvancedDamageSystem:dev`** when opening your pull request. The `main` branch is for releases.
- Read [AGENTS.md](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/AGENTS.md) for the design principles, architecture, and test instructions. Keep each pull request focused on one task and leave unrelated files alone.
- Preserve compatibility with existing saves, multiplayer, and public integrations unless a change has been agreed in advance.
- Update affected documentation, tooltips, and tutorial hints. Keep translation keys in all supported languages. English fallback text is fine where a translation is missing.
- For player-facing changes, update the current changelog in `modDesc.xml` in English, German, and French. Leave the version number unchanged.

English is preferred for issues, pull requests, code comments, and commit messages. If writing in English is difficult, feel free to use your own language.

### Using AI tools

You may use AI for any part of the work, including all of the code. Disclosure is optional. Have your tool read [AGENTS.md](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/AGENTS.md) before editing. You should be able to explain what the change does, what players should expect, and how you checked it. You are responsible for the result, including fixing problems raised during review.

## Prepare a pull request for review

Link the issue if there is one. Explain what changed, give steps to verify it, and report what you actually tested. List anything still unverified. Separate automated results from observations in FS25.

| When | What to check |
| --- | --- |
| Code changes | Run the relevant [automated tests](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/AGENTS.md#automated-test-suite) and add coverage where useful. Required GitHub checks must pass once enabled. |
| Gameplay or interface changes | Personally test the affected flow in FS25. Check the game log for new errors or warnings. Include screenshots or a video for visual changes. |
| Persistent state changes | Load a **copy** of an existing save, save it, reload it, and verify that the expected values survive. Keep the original untouched. |
| Synchronization changes | Test with a server and a connected client. Include a dedicated server if its behavior is affected. |

If you lack a multiplayer or dedicated server setup, say so in the pull request and ask for help. Another contributor can complete those checks before merge. Include the steps and expected results so they can reproduce your test.

## Review, credit, and licensing

The maintainer reviews submissions, may request revisions or further testing, and makes the final decisions on merges and releases. Please address review comments in the same pull request. A working implementation may still be declined for reasons of design, roadmap, performance, compatibility, or architecture.

The maintainer may refine contributions before or after merging while preserving author credit. We aim to recognize contributors in the README, highlight major features and their authors in release notes, and credit regular testers, translators, and asset creators.

Contributions are distributed under the project's [GNU GPLv3 license](LICENSE). Only submit code, models, sounds, or other materials you have the right to contribute under those terms. Include source and license information for third-party materials.

## Funding and financial contributions

Advanced Damage System is a free and open-source project maintained by id577 with the help of community contributors.

The project maintainer may receive voluntary donations, sponsorships, development funding, and other forms of financial support, subject to applicable licensing terms and GIANTS Software's policies.

Unless otherwise agreed in writing, community contributions are voluntary and do not create an entitlement to compensation, royalties, revenue sharing, or ownership of the project as a whole.

Contributors retain copyright over their original contributions and license them under the project's [GNU GPLv3 license](LICENSE).

Any paid development work will be agreed upon separately with the individuals involved.

Financial support will not grant exclusive access to gameplay features or influence the project's commitment to remaining free and open source.

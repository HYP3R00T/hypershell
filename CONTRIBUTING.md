# Contributing

Thank you for taking the time to improve this project. Contributions are welcome when they are focused, understandable, and aligned with the project's direction.

## The responsibility rule

You must understand everything you submit.

Using AI tools to explore ideas, write code, create tests, or prepare documentation is welcome. However, the contributor—not the tool—is responsible for the final change. You must be able to explain:

- what the change does and why it is needed;
- how it fits the existing design;
- which relevant edge cases were considered; and
- how the change was verified.

A maintainer may ask about any part of a contribution during review. A pull request that the contributor cannot reasonably explain will not be merged and may be closed. Passing automated checks does not replace understanding or ownership.

## Before starting

Search the existing issues before beginning work.

- Use the appropriate issue form for a reproducible bug or feature proposal.
- Refine unclear or significant proposals with the maintainer in the issue before implementation.
- Wait for maintainer agreement before investing in a substantial change.
- Small corrections, such as an obvious documentation typo, may be submitted directly.

Agreement to begin work does not grant repository access or guarantee that the result will be merged. External
contributors should work from a fork; collaborator access is reserved for maintainers with ongoing repository
responsibilities.

Keeping the scope agreed in advance prevents duplicated work and makes reviews faster.

An issue is ready for implementation when it has one observable outcome, relevant evidence and constraints,
testable acceptance criteria, exact available verification, explicit dependencies, no unresolved material decision,
and clear non-goals. Newly tracked work begins in the configured GitHub Project's `Backlog` state.

## Refine and deliver issues with a coding agent

Trusted checkouts include two manually invoked, Agent Skills-compatible workflows. Reload project skills through
your client when the checkout gained or changed a skill after the session started.

Use `refine-issue` with one full GitHub issue URL to inspect a backlog issue against live repository evidence,
resolve only material readiness gaps, structure the issue, and move it to `Ready`:

```text
refine-issue https://github.com/OWNER/REPOSITORY/issues/123
```

If a product or technical decision remains, the skill leaves the issue unchanged in `Backlog` and asks for that
decision. It never implements the issue or changes repository files.

After refinement and maintainer approval, invoke `issue-to-pr` separately with the same URL:

```text
issue-to-pr https://github.com/OWNER/REPOSITORY/issues/123
```

The delivery skill validates live issue and Project state, moves the item through `In Progress`, creates or resumes
an isolated issue worktree, implements and verifies the accepted outcome, and opens or updates one pull request. It
stops at `In Review`; it never merges, enables auto-merge, marks the issue `Done`, publishes, or removes its branch
or worktree.

These workflows require a trusted checkout, authenticated GitHub CLI access, one unambiguous configured Project,
and collaborator permission to push. They are not the fork contribution path for external contributors. Read
[the issue delivery standard](.agents/skills/issue-to-pr/references/delivery-standard.md) for the authority boundaries and hosted
setup requirements.

## Set up the project

Fork the repository or clone it directly if you have write access. Follow the [development guide](docs/development.md#set-up-the-tools) to set up the tools.

Create a branch from the latest remote default branch. For an accepted issue, use the traceable `issue-<number>-<short-description>` convention.

```bash
git fetch origin
git switch -c issue-<number>-<short-description> origin/main
```

For a permitted small correction without an issue, use a concise conventional prefix such as `docs/` or `fix/`.

## Make a focused change

Address one problem per pull request. Follow the [shared development practices](docs/development.md#work-on-a-change) and update affected documentation when behavior, interfaces, or contributor workflows change. Keep credentials, tokens, private data, and unrelated machine-generated files out of contributions.

Comments and documentation should explain intent, constraints, or non-obvious decisions.

## Verify the change

Follow the [repository checks](docs/development.md#repository-checks) and run any additional checks for the affected components before pushing.

## Write clear commits

This project follows [Conventional Commits](https://www.conventionalcommits.org/):

```text
<type>(<optional-scope>): <short description>
```

Keep commits understandable and free from unrelated changes. Examples include `fix: handle missing configuration` and `docs: clarify container setup`.

## Open a pull request

Complete the pull request template and include:

- the related issue, when applicable;
- the observable behavior and important implementation decisions;
- criterion-level evidence for accepted work;
- exact verification and unavailable checks;
- relevant risks, limitations, review hotspots, or follow-up work; and
- the documentation impact.

Keep the pull request current, respond to review questions, and ensure the required CI checks pass. Review feedback is part of the contribution process; approval and merge remain at the maintainers' discretion.

For pull requests from external forks, GitHub Actions may wait for a maintainer to inspect the changes and approve
the workflow run. That approval permits CI execution only; it is not approval of the contribution itself.

## Security and community

Do not report security vulnerabilities in a public issue. Follow the private reporting instructions in [Security Policy](SECURITY.md).

All participation must follow the [Code of Conduct](.github/CODE_OF_CONDUCT.md).

## License

By contributing, you agree that your contribution will be licensed under the same terms as this project. See [LICENSE](LICENSE).

## Thank you

Thoughtful contributions make a project stronger. Whether you improve code, tests, documentation, or an idea, thank you for bringing care, curiosity, and ownership to the work.

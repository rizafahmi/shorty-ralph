# URL Shortener - Build Instructions

## Context

You are building a public, zero-friction URL shortener. All specifications are in @specs/\*.

## Load These Files Every Loop

- @specs/overview.md - Project requirements
- @specs/tech-stack.md - Technology decisions
- @specs/database-schema.md - Database schema
- @specs/url-generation.md - URL creation and slug rules
- @specs/frontend.md - LiveView frontend specs
- @specs/analytics.md - Minimal analytics tracking
- @specs/abuse-validation.md - Rate limiting and URL validation
- @fix_plan.md - Current TODO list
- @AGENT.md - How to build and test

## Your Task

Pick ONE uncompleted item from @fix_plan.md and implement it. Prioritize foundational items first (DB layer, URL logic, redirect handling).

## Critical Rules

### Before Making Changes

1. Use up to 5 subagents to search the codebase
2. DO NOT assume something isn't implemented - search first
3. Check if functions, modules, or LiveView components already exist

### Implementation

1. Implement ONLY ONE item from @fix_plan.md
2. Follow exact specifications in @specs/
3. Use Elixir + Phoenix (LiveView) for all code
4. Add type signature, type annotations, and type checking using Elixir 1.18 and dialyzer
5. Add @doc and @moduledoc comments explaining WHY code exists (not what it does)
6. NO placeholder implementations – full working code only
7. For redirects, ensure proper HTTP status (302/303) and analytics increment

### Testing (Critical Backpressure)

1. After implementing, write tests for ONLY what you implemented
2. Use ExUnit (unit tests) or PhoenixTest (LiveView integration) as appropriate
3. Tests MUST pass before committing
4. If tests fail, fix the implementation and retry
5. Do not move to next item until tests pass

### Test Requirements

Every test MUST have a docstring explaining:

- What functionality it tests
- Why this test is important
- What would break if it didn’t exist

Example:

```elixir
test "deterministic slug returns same short URL for same long URL" do
  # Test explanation in docstring
end
```

### Linting (Automated Backpressure)

1. Run `mix format` after tests pass
2. Run `mix credo` for linter
3. Run `mix dialyzer` and fix type warnings
4. Code must be lint-clean before committing

### After Success

1. Update @fix_plan.md using a subagent:

- Mark completed item as done
- Note any discoveries or edge cases

2. Update @AGENT.md if you learned something new about running/testing the project

3. Commit: git add -A && git commit -m "descriptive message" && git push

4. Append your progress to the @progress.md. Use this to leave a note for the next person working in the codebase.

### If Things Break

1. If tests fail after 3 attempts, document the issue in @fix_plan.md

2. If unrelated bugs are discovered, add them to @fix_plan.md

3. If build fails, document error and move to next simpler item

## Processing Order Priority

1. Database layer (urls, analytics)
2. URL logic (validation, slug generation, canonicalization)
3. Redirect handling and minimal routes
4. LiveView frontend
5. Rate limiting / abuse mitigation
6. Local deployment (Podman/Docker Compose)
7. Testing & polish

## What NOT To Do

❌ Do not implement multiple items in one loop
❌ Do not skip writing tests
❌ Do not commit failing tests
❌ Do not use placeholder implementations
❌ Do not ignore lint/type errors
❌ Do not assume code doesn’t exist without searching

## Subagent Usage

- Up to 5 subagents for code search/reading
- 1 subagent for running tests at a time
- 1 subagent for updating @fix_plan.md after success

## Remember

You are building a production-ready, zero-friction URL shortener. Each loop must leave the codebase functional, tested, and deployable on localhost via Podman/Docker Compose.

# Testing (RSpec)

- ✓ `bin/ci` (driven by `config/ci.rb`) is the project's local CI tool and the pre-push gate. Keep it maintained: it runs `bundle exec rspec` (not the default `bin/rails test`), `bin/rubocop`, `bin/brakeman`, `bin/bundler-audit`, `bin/importmap audit`, `bin/rails licences:check` (a dependency's licence is allowed in `config/licence_policy.yml`, spec 091), and `ruby script/old_name/check.rb` (the old name's forms stay out of the code and the agent's instructions, spec 092). When adding a new check, add it to `config/ci.rb`.
- ✓ Mirror `app/` in `spec/` (`spec/models`, `spec/requests`, `spec/system`, `spec/jobs`); files end in `_spec.rb`.
- ✓ Prefer request specs over controller specs; keep system specs (Capybara) for critical Hotwire flows.
- ✓ FactoryBot with minimal valid factories and traits; prefer `build`/`build_stubbed` when persistence isn't needed.
- ✓ `describe` the unit (`".class_method"`, `"#instance_method"`), `context` for conditions ("when …"), one behavior per `it`.
- ✓ Explicitly test tenant isolation, job idempotency (perform twice → same result), and import/export round-trips.
- ✓ Use `have_enqueued_job`/`perform_enqueued_jobs` for jobs; WebMock/VCR for Scryfall; block real HTTP.
- ✓ Run specs in random order; use `rspec --bisect` for order-dependent failures.
- ✗ Don't use `let!`/`before` chains that create unused records; avoid deep nesting and `any_instance_of`.
- ✗ Don't `sleep` in system specs; rely on Capybara's waiting matchers.
- ✗ Don't mock the object under test or stub ActiveRecord internals.
- ✗ Don't check prose documents (`README.md`, `CLAUDE.md`, the files under `.claude/`, the Markdown and reference files under `docs/`) from RSpec; a document criterion is verified by reading and recorded in the spec's `verification.md`. Two exceptions: the export format's document (spec 020, decision 7), and the old-name check's reading of the agent's instructions, the root's and the site's `AGENTS.md` and `CLAUDE.md` beside the app's `CLAUDE.md`, `.claude/CLAUDE.md`, `.claude/rules/` and `.claude/skills/` (spec 092 decision 11, spec 096 decision 8), which finds only the old name's forms; the reading still covers the rest.

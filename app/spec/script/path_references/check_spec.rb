require "rails_helper"
require "tmpdir"
require Rails.root.join("script/path_references/check").to_s

# Spec 097: the contract of the path-reference script, each example on a real sandbox repository that has a "move" commit.
RSpec.describe PathReferences::Check, :git_sandbox, type: :model do # rubocop:disable RSpec/SpecFilePathFormat -- the file is script/path_references/check.rb
  include PathReferencesSandbox

  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def verdicts(before:, after_files: {})
    build_move_sandbox(dir, before:, after_files:)
    described_class.new(dir).call.findings.map(&:verdict)
  end

  it "reports a moved link (AC-1.1)", :aggregate_failures do
    build_move_sandbox(dir, before: {
      "docs/roadmap.md" => "[spec](specs/001-x/spec.md)\n", "docs/specs/001-x/spec.md" => "# x\n"
    })
    result = described_class.new(dir).call
    expect(result.findings.map(&:verdict)).to eq([ :moved ])
    expect(result.findings.first.place).to eq("app/docs/specs/001-x/spec.md")
    expect(result.exit_status).to eq(1)
  end

  it "counts a never-existing path as history (AC-1.3)" do
    expect(verdicts(before: { "docs/roadmap.md" => "[x](specs/009-never/spec.md)\n" })).to eq([ :history ])
  end

  it "leaves a pinned pointer (AC-1.4)" do
    expect(verdicts(before: { "docs/roadmap.md" => "`git show 0123abc^:docs/specs/001-x/plan.md`\n" })).to eq([ :pinned ])
  end
end

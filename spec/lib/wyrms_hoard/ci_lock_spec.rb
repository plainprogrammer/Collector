require "rails_helper"
require "tmpdir"
require Rails.root.join("lib/wyrms_hoard/ci_lock").to_s

# Spec 093 decision 4's lock.
RSpec.describe WyrmsHoard::CiLock, type: :lib do
  # Forks a real process that takes the lock, reports its pid and waits; returns [pid, release_writer].
  def hold_in_child(path, group)
    ready_r, ready_w = IO.pipe
    stop_r, stop_w = IO.pipe
    pid = fork do
      ready_r.close
      stop_w.close
      described_class.acquire!(path:, group:)
      ready_w.puts "ready"
      ready_w.close
      stop_r.read
      exit!(0)
    end
    ready_w.close
    stop_r.close
    ready_r.gets
    ready_r.close
    children << [ pid, stop_w ]
    pid
  end

  let(:children) { [] }

  after do
    children.each do |pid, stop_w|
      stop_w.close unless stop_w.closed?
      Process.kill("KILL", pid) rescue nil # rubocop:disable Style/RescueModifier -- the child may already be gone
      Process.wait(pid) rescue nil # rubocop:disable Style/RescueModifier -- already reaped
    end
  end

  it "takes a free lock and writes its process id and group (AC-1.12)" do
    Dir.mktmpdir("ci_lock") do |dir|
      path = File.join(dir, "ci.lock")
      lock = described_class.acquire!(path:, group: :rspec)

      expect(File.read(path)).to eq("#{Process.pid} rspec\n")
    ensure
      lock&.release
    end
  end

  it "refuses a lock another live process holds, naming its pid and group", :aggregate_failures do
    Dir.mktmpdir("ci_lock") do |dir|
      path = File.join(dir, "ci.lock")
      child = hold_in_child(path, :rspec)

      expect { described_class.acquire!(path:, group: :fast) }
        .to raise_error(described_class::Held, "Another bin/ci run holds #{path}: process #{child}, group rspec")
    end
  end

  it "is taken over when its holder was killed" do
    Dir.mktmpdir("ci_lock") do |dir|
      path = File.join(dir, "ci.lock")
      child = hold_in_child(path, :rspec)
      Process.kill("KILL", child)
      Process.wait(child)

      lock = described_class.acquire!(path:, group: :fast)

      expect(File.read(path)).to eq("#{Process.pid} fast\n")
    ensure
      lock&.release
    end
  end

  it "is free again after release, for another process" do
    Dir.mktmpdir("ci_lock") do |dir|
      path = File.join(dir, "ci.lock")
      described_class.acquire!(path:, group: :rspec).release

      child = hold_in_child(path, :fast)

      expect(File.read(path)).to eq("#{child} fast\n")
    end
  end
end

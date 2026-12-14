require "rails_helper"

RSpec.describe "what a backup holds (spec 030 decisions 2 and 3)", :backup, type: :model do
  let(:transient) { { "ImportUpload" => %i[file] } } # spec 028's stored import file: one hour, restored without its file (ADR 0022)
  let(:advice) do
    "Spec 081 decision 6 (spec 030 decision 2): decide what a backup does with it, then update that decision, " \
      "docs/backup-restore.md and the README's Backup and restore section, and list it here"
  end

  def attachments_of(models)
    models.to_h { [ it.name, it.reflect_on_all_attachments.map(&:name) ] }.reject { |_name, names| names.empty? }
  end

  def unlisted(models)
    attachments_of(models).filter_map { |name, names| [ name, names - transient.fetch(name, []) ] if (names - transient.fetch(name, [])).any? }.to_h
  end

  def application_models
    Rails.application.eager_load!
    (ApplicationRecord.descendants + PricesRecord.descendants).select { it.name && !it.abstract_class? && Object.const_defined?(it.name) }
  end

  it "knows every collector-owned attachment: only ImportUpload's, listed as transient (AC-5.5)" do
    expect(unlisted(application_models)).to be_empty, advice
  end

  it "would notice a new attachment (a negative control for the guard above)" do
    cover = Class.new(ApplicationRecord) do
      self.table_name = "accounts"
      def self.name = "CoverPhotoOwner"
      has_one_attached :photo
    end

    expect(unlisted([ cover ])).to eq("CoverPhotoOwner" => [ :photo ])
  end

  # Spec 081 decision 6 (supersedes spec 030 AC-5.5's four): what the backup holds, and why the rest stay out.
  def held_databases = %w[primary prices]
  def left_out = { "queue" => "jobs in flight are lost; db:prepare creates it empty", "cache" => "it refills", "cable" => "it is ephemeral" }

  it "knows exactly the five production databases, and holds the primary and prices ones (spec 081 AC-6.1)", :aggregate_failures do
    names = ActiveRecord::DatabaseConfigurations.new(Rails.application.config.database_configuration)
      .configs_for(env_name: "production").map(&:name)

    expect(names).to match_array(held_databases + left_out.keys), advice
    expect(WyrmsHoard::Backup::HELD.keys).to eq(held_databases), advice
  end

  def uncascaded_session_keys
    connection = ActiveRecord::Base.connection
    connection.tables.flat_map { |table| connection.foreign_keys(table).select { it.to_table == "sessions" && it.on_delete != :cascade }.map { [ table, it.column ] } }
  end

  it "cascades every foreign key to sessions, which the restore's DELETE FROM sessions relies on (decision 3)" do
    expect(uncascaded_session_keys).to be_empty,
      "Spec 030 decision 3: a table whose foreign key to sessions doesn't cascade on delete makes backup:restore stop on its sessions step; " \
      "give the key on_delete: :cascade (or decide what the restore does with the table's rows, and update decision 3's list of cleared tables)"
  end

  it "would notice a foreign key to sessions that doesn't cascade (a negative control for the guard above)" do
    ActiveRecord::Base.connection.create_table(:cover_session_notes) { it.references :session, foreign_key: true }

    expect(uncascaded_session_keys).to eq([ [ "cover_session_notes", "session_id" ] ])
  end

  it "uses no Active Record encryption, so no secret protects any data in the database (AC-4.3)", :aggregate_failures do
    encrypting = application_models.select { it.respond_to?(:encrypted_attributes) && it.encrypted_attributes.present? }
    # config.active_record.encryption is not blank under load_defaults 8.1 (the 7.1 defaults set hash_digest_class and
    # support_sha1_for_non_deterministic_encryption), so check what AC-4.3 names: the keys. Credentials are never read here.
    keys = Rails.application.config.active_record.encryption.to_h.slice(:primary_key, :deterministic_key, :key_derivation_salt)
    declaring = Dir[Rails.root.join("app/**/*.rb").to_s].select { File.read(it).match?(/^\s*encrypts\s/) }

    expect(encrypting.map(&:name)).to be_empty,
      "Spec 030 decision 3: a model that encrypts needs the procedure's secrets section and decision 3 to say what the secret then protects"
    expect(declaring).to be_empty
    expect(keys).to be_empty
  end

  it "has no route, controller or view named for a backup, and no route runs the tasks (AC-6.2)", :aggregate_failures do
    routes = Rails.application.routes.routes.map { |route| [ route.path.spec.to_s, route.defaults[:controller], route.defaults[:action], route.name ].join(" ") }

    expect(routes.grep(/backup/i)).to be_empty
    expect(Dir[Rails.root.join("app/{controllers,views}/**/*backup*").to_s]).to be_empty
  end

  it "keeps core code free of any collectible: the backup's files name neither MTG nor Scryfall (FR-5)", :aggregate_failures do
    files = Dir[Rails.root.join("lib/wyrms_hoard/backup.rb").to_s, Rails.root.join("lib/wyrms_hoard/backup/*.rb").to_s, Rails.root.join("lib/tasks/backup.rake").to_s]

    expect(files.size).to eq(10)
    expect(files.select { File.read(it).match?(/MTG|Scryfall/) }).to be_empty
  end
end

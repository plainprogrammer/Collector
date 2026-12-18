require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

require_relative "../lib/wyrms_hoard/trusted_proxies"

module WyrmsHoard
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    # wyrms_hoard/backup is the operator's backup and restore (spec 030): required by path before the app boots, never autoloaded.
    # wyrms_hoard/ci_groups, wyrms_hoard/ci_shard and wyrms_hoard/push_scope are bin/ci's and the pre-push hook's development
    # tooling (spec 035), and wyrms_hoard/repository_layout the layout helper they share (spec 095): required by path,
    # never autoloaded.
    # wyrms_hoard/ci_workers, ci_lock, ci_worker_run and ci_worker_databases are bin/ci's parallel workers (spec 093);
    # wyrms_hoard/test_worker is read by config/environments/test.rb before the app loads, and wyrms_hoard/setup_steps by
    # bin/setup (spec 093): all required by path, never autoloaded.
    # wyrms_hoard/start_check is the container's start check (spec 086): required by path from lib/tasks/start.rake, never autoloaded.
    config.autoload_lib(ignore: %w[assets tasks wyrms_hoard/backup.rb wyrms_hoard/backup wyrms_hoard/ci_groups.rb wyrms_hoard/ci_shard.rb wyrms_hoard/push_scope.rb wyrms_hoard/repository_layout.rb wyrms_hoard/ci_workers.rb wyrms_hoard/ci_lock.rb wyrms_hoard/ci_worker_run.rb wyrms_hoard/ci_worker_databases.rb wyrms_hoard/test_worker.rb wyrms_hoard/setup_steps.rb wyrms_hoard/start_check.rb])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Don't generate system test files.
    config.generators.system_tests = nil

    # Downloaded catalog source files live on the persistent storage volume.
    config.x.catalog_download_dir = Rails.root.join("storage/catalog")

    # Reverse proxies whose X-Forwarded-For is trusted (spec 004 AC-4.8).
    config.action_dispatch.trusted_proxies = WyrmsHoard::TrustedProxies.parse(ENV["WYRMS_HOARD_TRUSTED_PROXIES"])
    config.x.sign_in_rate_limit_store = nil # nil: Rails.cache

    # Card scanner measurement mode (spec 007 Story 5): off unless an environment sets it.
    config.x.scanner_measurement = nil

    # Art matching for the card scanner (spec 011): off until config/initializers/art_matching.rb reads the environment.
    config.x.mtg_art_matching = false

    # The open catalog (spec 023): off until config/initializers/public_catalog.rb reads the environment.
    config.x.public_catalog = false

    # Fields render unwrapped when a record has errors; the views draw them (spec 044, ADR 0026).
    config.action_view.field_error_proc = ->(html_tag, _instance) { html_tag }
  end
end

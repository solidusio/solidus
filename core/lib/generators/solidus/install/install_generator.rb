# frozen_string_literal: true

require "rails/version"
require "rails/generators"
require "rails/generators/app_base"

module Solidus
  # @private
  class InstallGenerator < Rails::Generators::AppBase
    argument :app_path, type: :string, default: Rails.root

    CORE_MOUNT_ROUTE = "mount Spree::Core::Engine"

    FRONTENDS = [
      {name: "starter", description: "Generate all necessary controllers and views directly in your Rails app", default: true},
      {name: "none", description: "Skip installing a frontend"}
    ]

    AUTHENTICATIONS = [
      {name: "devise", description: "Install and configure the standard `devise` integration", default: true},
      {name: "existing", description: "Integrate and configure an existing `devise` setup"},
      {name: "custom", description: "A starter configuration for rolling your own authentication system"},
      {name: "none", description: "Don't add any configuration for authentication"}
    ]

    PAYMENT_METHODS = [
      {name: "paypal", description: "Install `solidus_paypal_commerce_platform`", default: true},
      {name: "stripe", description: "Install `solidus_stripe`", default: false},
      {name: "braintree", description: "Install `solidus_braintree`", default: false},
      {name: "none", description: "Skip installing a payment method", default: false}
    ]

    class_option :migrate, type: :boolean, default: true, banner: "Run Solidus migrations"
    class_option :seed, type: :boolean, default: true, banner: "Load seed data (migrations must be run)"
    class_option :sample, type: :boolean, default: true, banner: "Load sample data (migrations and seeds must be run)"
    class_option :active_storage, type: :boolean, default: true, banner: "Install ActiveStorage as image attachments handler for products and taxons"
    class_option :admin_preview, type: :boolean, default: true, desc: "Install the admin preview"
    class_option :build_admin_tailwind, type: :boolean, default: true, desc: "Build and install Solidus Admin Tailwind CSS file and rake tasks"
    class_option :auto_accept, type: :boolean
    class_option :user_class, type: :string, desc: "The class used for users (e.g. \"User\"). Migrations create foreign keys to its table"
    class_option :admin_email, type: :string
    class_option :admin_password, type: :string
    class_option :mount_point, type: :string, desc: "Indicates where Solidus should be mounted. Defaults to '/'"

    class_option :frontend, type: :string, enum: FRONTENDS.map { _1[:name] }, default: nil, desc: "Indicates which frontend to install."
    class_option :authentication, type: :string, enum: AUTHENTICATIONS.map { _1[:name] }, default: nil, desc: "Indicates which authentication system to install."
    class_option :payment_method, type: :string, enum: PAYMENT_METHODS.map { _1[:name] }, default: nil, desc: "Indicates which payment method to install."

    source_root "#{__dir__}/templates"

    def self.exit_on_failure?
      true
    end

    def prepare_options
      @selected_frontend = selected_option_for(
        "frontend",
        selected: ENV["FRONTEND"] || options[:frontend],
        available_options: FRONTENDS
      )

      @selected_authentication = selected_option_for(
        "authentication",
        selected:
          ("devise" if @selected_frontend == "starter") ||
          ("devise" if has_gem?("solidus_auth_devise")) ||
          ENV["AUTHENTICATION"] || options[:authentication],
        available_options: AUTHENTICATIONS
      )

      @selected_payment_method = selected_option_for(
        "payment method",
        selected:
          ("paypal" if has_gem?("solidus_paypal_commerce_platform")) ||
          ("stripe" if has_gem?("solidus_stripe")) ||
          ("bolt" if has_gem?("solidus_bolt")) ||
          ENV["PAYMENT_METHOD"] || options[:payment_method],
        available_options: PAYMENT_METHODS
      )

      @run_migrations = options[:migrate] && run_migrations_with_default_user_class?
      @load_seed_data = options[:seed] && @run_migrations
      @load_sample_data = options[:sample] && @run_migrations && @load_seed_data

      # Silence verbose output (e.g. Rails migrations will rely on this environment variable)
      ENV["VERBOSE"] = "false"

      # No reason to check for their presence if we're about to install them
      ENV["SOLIDUS_SKIP_MIGRATIONS_CHECK"] = "true"
    end

    def install_routes
      if Pathname(app_path).join("config", "routes.rb").read.include? CORE_MOUNT_ROUTE
        say_status :route_exist, CORE_MOUNT_ROUTE, :blue
      else
        say_status :installing, "solidus routes"
        mount_point = options[:mount_point] || ask_with_default(
          desc: 'Where would you like to mount Solidus? (E.g. "/store" or "/shop")',
          default: "/"
        )

        shell.mute do
          route <<~RUBY
            # This line mounts Solidus's routes in your application.
            #
            # Unless you manually picked only a subset of Solidus components, this will mount routes for:
            #   - solidus_backend
            #   - solidus_api
            # This means, any requests to URLs such as /admin/products, will go to Spree::Admin::ProductsController.
            #
            # If you are using the Starter Frontend as your frontend, be aware that all the storefront routes are defined
            # separately in this file and are not part of the Spree::Core::Engine engine.
            #
            # If you would like to change where this engine is mounted, simply change the :at option to something different.
            # We ask that you don't use the :as option here, as Solidus relies on it being the default of "spree"
            #{CORE_MOUNT_ROUTE}, at: '#{mount_point}'
          RUBY
        end
      end
    end

    def add_files
      template "config/initializers/spree.rb.tt", "config/initializers/spree.rb"
    end

    def install_file_attachment
      if options[:active_storage]
        say_status :assets, "Active Storage", :green
        rake "active_storage:install", abort_on_failure: true
      else
        say_status :assets, "Paperclip", :green
        gsub_file "config/initializers/spree.rb", "::ActiveStorageAttachment", "::PaperclipAttachment"
      end
    end

    def install_image_processor
      return unless options[:active_storage]

      # Active Storage falls back to MiniMagick when no processor is configured.
      processor = Rails.application.config.active_storage.variant_processor || :mini_magick
      gem_name = {vips: "ruby-vips", mini_magick: "mini_magick"}[processor.to_sym]
      return unless gem_name

      gemfile = Pathname(app_path).join("Gemfile")
      return unless gemfile.exist?
      return if gemfile.read.match?(/^\s*gem\s+["']#{gem_name}["']/)

      say_status :installing, gem_name, :blue
      bundle_command "add #{gem_name} --require=false"
    end

    def setup_assets
      empty_directory "app/assets/images"

      %w[javascripts stylesheets images].each do |path|
        empty_directory "vendor/assets/#{path}/spree/backend" if defined?(Spree::Backend) || Rails.env.test?
      end

      if defined?(Spree::Backend) || Rails.env.test?
        template "vendor/assets/javascripts/spree/backend/all.js"
        template "vendor/assets/stylesheets/spree/backend/all.css"
      end
    end

    def create_overrides_directory
      empty_directory "app/overrides"
    end

    def include_seed_data
      append_file "db/seeds.rb", <<~RUBY
        Spree::Core::Engine.load_seed
      RUBY
    end

    def install_migrations
      say_status :copying, "migrations"
      rake "railties:install:migrations", abort_on_failure: true
    end

    def create_database
      say_status :creating, "database"
      rake "db:create", abort_on_failure: true
    end

    def run_migrations
      if @run_migrations
        say_status :running, "migrations"

        rake "db:migrate", abort_on_failure: true
      else
        say_status :skipping, "migrations (don't forget to run rake db:migrate)"
      end
    end

    def install_subcomponents
      apply_template_for :authentication, @selected_authentication
      apply_template_for :payment_method, @selected_payment_method
      apply_template_for :frontend, @selected_frontend
    end

    def install_solidus_admin
      return unless options[:admin_preview]

      say_status :installing, "SolidusAdmin", :blue
      unless File.read(app_path.join("Gemfile")).include?("solidus_admin")
        bundle_command 'add solidus_admin -v ">= 0.2"'
      end
      generate "solidus_admin:install #{"--tailwind" if options[:build_admin_tailwind]}"
    end

    def populate_seed_data
      if @load_seed_data
        say_status :loading, "seed data"
        rake_options = []
        rake_options << "AUTO_ACCEPT=1" if options[:auto_accept]
        rake_options << "ADMIN_EMAIL=#{options[:admin_email]}" if options[:admin_email]
        rake_options << "ADMIN_PASSWORD=#{options[:admin_password]}" if options[:admin_password]

        rake("db:seed #{rake_options.join(" ")}", abort_on_failure: true)
      else
        say_status :skipping, "seed data (you can always run rake db:seed)"
      end
    end

    def load_sample_data
      if @load_sample_data
        say_status :loading, "sample data"
        rake "spree_sample:load", abort_on_failure: true
      else
        say_status :skipping, "sample data (you can always run rake spree_sample:load)"
      end
    end

    def complete
      say_status :complete, "Solidus has been installed successfully. Enjoy!"
    end

    private

    # Migrations add foreign keys to the table of `Spree.user_class`, so changing
    # the user class after running them leaves those keys pointing to the old
    # table. Give the chance to skip them when the user class is not set yet.
    def run_migrations_with_default_user_class?
      return true if options[:user_class].present?
      return true unless %w[custom none].include?(@selected_authentication)

      say_status :warning, <<~TEXT.squish, :yellow
        Migrations create foreign keys to the "spree_users" table, used by the
        default user class. If you are going to use your own user class, skip
        them now, set `Spree.user_class` in config/initializers/spree.rb and
        run them afterwards, or install again with `--user_class=YourUserClass`.
      TEXT
      return true if options[:auto_accept]

      ask_with_description(
        desc: "Would you like to run the migrations now? [yes] or [no]",
        limited_to: %w[yes no],
        default: "yes"
      ) == "yes"
    end

    def bundle_command(command, env = {})
      # Make `bundle install` less verbose by skipping the "Using ..." messages
      super(command, env.reverse_merge("BUNDLE_SUPPRESS_INSTALL_USING_MESSAGES" => "true"))
    ensure
      Bundler.reset_paths!
    end

    def ask_with_default(desc:, default:)
      if options[:auto_accept]
        say_status :using, "#{default} (default)"
        return default
      end

      default_label = " (#{set_color :default, :bold}: \"#{default}\")" if default

      say_status :question, "#{desc}#{default_label}.", :yellow
      answer = ask(set_color("answer:".rjust(13), :blue, :bold)).to_s.downcase.presence

      case answer
      when nil
        say_status :using, "#{default} (default)"
        default
      else
        say_status :using, answer
        answer
      end
    end

    def ask_with_description(desc:, limited_to:, default:)
      loop do
        say_status :question, desc, :yellow
        answer = ask(set_color("answer:".rjust(13), :blue, :bold)).to_s.downcase.presence

        case answer
        when nil
          say_status :using, "#{default} (default)"
          break default
        when *limited_to.map(&:to_s)
          say_status :using, answer
          break answer
        else say_status :error, "Please select a valid answer:", :red
        end
      end
    end

    def apply_template_for(topic, selected)
      template_path = Dir["#{__dir__}/app_templates/#{topic}/*.rb"].find do |path|
        File.basename(path, ".rb") == selected
      end

      unless template_path
        say_status :warning, "Unknown #{topic}: #{selected.inspect}, attempting to run it with `rails app:template`"
        template_path = selected
      end

      say_status :installing, "[#{topic}] #{selected}", :blue
      apply template_path
    end

    def with_env(vars)
      original = ENV.to_hash
      vars.each { |k, v| ENV[k] = v }

      begin
        yield
      ensure
        ENV.replace(original)
      end
    end

    def has_gem?(name)
      Bundler.locked_gems.dependencies[name]
    end

    def selected_option_for(name, selected:, available_options:)
      return selected if selected

      option_description = ->(name:, description:, default: false, **) do
        default_label = " (#{set_color :default, :bold})" if default

        "- [#{set_color name, :bold}] #{description}#{default_label}."
      end

      default = available_options.find { _1[:default] }
      (options[:auto_accept] && default[:name]) || ask_with_description(
        default: default[:name],
        limited_to: available_options.map { _1[:name] },
        desc: <<~TEXT
          Which #{name} would you like to use?
          #{available_options.map { option_description[**_1] }.join("\n")}
        TEXT
      )
    end
  end
end

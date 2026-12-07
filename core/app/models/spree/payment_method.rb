# frozen_string_literal: true

require "spree/preferences/statically_configurable"

module Spree
  # A base class to be used for implementing payment methods. It uses single-
  # table inheritance to store all implemented payment methods in the
  # +spree_payment_methods+ table.
  #
  # This class is not meant to be instantiated. Always create instances of
  # payment methods via their subclass.
  #
  # Custom payment method integrations often require custom configuration
  # settings that must be manageable by admin users. Consult the documentation
  # for +Spree::Preferences+ before starting your integration. It may help you
  # avoid writing unnecessary application code for your Solidus admin interface.
  #
  # == Asynchronous responses
  #
  # Some payment service providers confirm the result of an operation later,
  # for example through a webhook. A gateway can signal this by overriding the
  # +performed_async?+ method and returning +true+ for the action that is
  # performed asynchronously.
  #
  # Solidus will record the response and leave the payment in the
  # +processing+ state instead of moving it to +pending+, +completed+ or
  # +void+. The integration is then responsible for transitioning the
  # payment when the provider reports the final result, e.g. with
  # +Spree::Payment#pend!+, +#complete!+, +#void!+ or +#failure!+. Solidus
  # will not capture a payment again while it is +processing+.
  class PaymentMethod < Spree::Base
    include Spree::Preferences::Persistable

    class UnsupportedPaymentMethod < StandardError; end

    preference :server, :string, default: "test"
    preference :test_mode, :boolean, default: true

    include Spree::SoftDeletable

    acts_as_list

    validates :name, :type, presence: true

    has_many :payments, class_name: "Spree::Payment", inverse_of: :payment_method
    has_many :credit_cards, class_name: "Spree::CreditCard"
    has_many :store_payment_methods, inverse_of: :payment_method
    has_many :stores, through: :store_payment_methods

    scope :ordered_by_position, -> { order(:position) }
    scope :active, -> { where(active: true) }
    scope :available_to_users, -> { where(available_to_users: true) }
    scope :available_to_admin, -> { where(available_to_admin: true) }
    scope :available_to_store, ->(store) do
      raise ArgumentError, "You must provide a store" if store.nil?
      store.payment_methods.empty? ? all : where(id: store.payment_method_ids)
    end

    delegate :authorize, :purchase, :capture, :void, :credit, to: :gateway

    include Spree::Preferences::StaticallyConfigurable

    self.allowed_ransackable_attributes = %w[name description]

    # Custom ModelName#human implementation to ensure we don't refer to
    # subclasses as just "PaymentMethod"
    class ModelName < ActiveModel::Name
      # Similar to ActiveModel::Name#human, but skips lookup_ancestors
      def human(options = {})
        defaults = [
          i18n_key,
          options[:default],
          @human
        ].compact
        options = {scope: [:activerecord, :models], count: 1, default: defaults}.merge!(options.except(:default))
        I18n.translate(defaults.shift, **options)
      end
    end

    class << self
      def model_name
        ModelName.new(self, Spree)
      end

      def find_sti_class(type_name)
        super
      rescue ActiveRecord::SubclassNotFound
        raise UnsupportedPaymentMethod, "Found invalid payment type '#{type_name}'.\n" \
          "This may happen after switching payment service provider, when payment methods " \
          "reference old types that are not supported any more.\n" \
          "If that is the case, consider running 'rake payment_method:deactivate_unsupported_payment_methods' " \
          "to fix the issue."
      end
    end

    # Represents the gateway of this payment method
    #
    # The gateway is responsible for communicating with the providers API.
    #
    # It implements methods for:
    #
    #     - authorize
    #     - purchase
    #     - capture
    #     - void
    #     - credit
    #
    def gateway
      gateway_options = options
      gateway_options.delete :login if gateway_options.key?(:login) && gateway_options[:login].nil?

      # All environments except production considered to be test
      test_server = gateway_options[:server] != "production"
      test_mode = gateway_options[:test_mode]

      gateway_options[:test] = (test_server || test_mode)

      @gateway ||= gateway_class.new(gateway_options)
    end

    # Represents all preferences as a Hash
    #
    # Each preference is a key holding the value(s) and gets passed to the gateway via +gateway_options+
    #
    # @return Hash
    def options
      preferences.to_hash
    end

    # The class that will store payment sources (re)usable with this payment method
    #
    # Used by Spree::Payment as source (e.g. Spree::CreditCard in the case of a credit card payment method).
    #
    # Returning nil means the payment method doesn't support storing sources (e.g. Spree::PaymentMethod::Check)
    def payment_source_class
      raise ::NotImplementedError, "You must implement payment_source_class method for #{self.class}."
    end

    # Used as partial name for your payment method
    #
    # Currently your payment method needs to provide these partials:
    #
    #     1. app/views/spree/checkout/payment/_{partial_name}.html.erb
    #     The form your customer enters the payment information in during checkout
    #
    #     2. app/views/spree/checkout/existing_payment/_{partial_name}.html.erb
    #     The payment information of your customers reusable sources during checkout
    #
    #     3. app/views/spree/admin/payments/source_forms/_{partial_name}.html.erb
    #     The form an admin enters payment information in when creating orders in the backend
    #
    #     4. app/views/spree/admin/payments/source_views/_{partial_name}.html.erb
    #     The view that represents your payment method on orders in the backend
    #
    #     5. app/views/spree/api/payments/source_views/_{partial_name}.json.jbuilder
    #     The view that represents your payment method on orders through the api
    #
    def partial_name
      type.demodulize.underscore
    end

    # Whether the amount of a payment using this payment method can be changed
    # after the customer has submitted it. Only return true if the payment
    # gateway charges the amount it is sent when the payment is processed, not
    # an amount the customer approved earlier.
    #
    # @see Spree::AppConfiguration#balance_checkout_payment_before_complete
    # @return [Boolean] whether the amount can be changed (default: +false+)
    def allows_amount_changes?
      false
    end

    def payment_profiles_supported?
      false
    end

    def source_required?
      true
    end

    # Custom gateways can redefine this method to return reusable sources for an order.
    # See {Spree::PaymentMethod::CreditCard#reusable_sources} as an example
    def reusable_sources(_order)
      []
    end

    def auto_capture?
      auto_capture.nil? ? Spree::Config.auto_capture : auto_capture
    end

    # Check if given source is supported by this payment method
    #
    # Please implement validation logic in your payment method implementation
    #
    # @see Spree::PaymentMethod::CreditCard#supports?
    def supports?(_source)
      true
    end

    # Used by Spree::Payment#cancel!
    #
    # Implement `try_void` on your payment method implementation to handle void attempts.
    # In that method return a ActiveMerchant::Billing::Response object if the void succeeds.
    # Return +false+ or +nil+ if the void is not possible anymore - because it was already processed by the bank.
    # Solidus will refund the amount of the payment in this case.
    #
    # A successful asynchronous response (see "Asynchronous responses" above)
    # counts as a successful void attempt: the payment is left +processing+
    # and no refund is created.
    #
    # This default implementation will void the payment if void succeeds,
    # otherwise it returns false.
    #
    # @api public
    # @param payment [Spree::Payment] the payment to void
    # @return [ActiveMerchant::Billing::Response|FalseClass]
    def try_void(payment)
      void_attempt = if payment.payment_method.payment_profiles_supported?
        void(payment.transaction_id, payment.source, {originator: payment})
      else
        void(payment.transaction_id, {originator: payment})
      end

      return void_attempt if void_attempt.success?

      false
    end

    def store_credit?
      is_a? Spree::PaymentMethod::StoreCredit
    end

    # Whether the payment method responses for the given action are asynchronous
    # or not. Any action that returns true will leave the payment in the
    # +processing+ state until the gateway reports the final result instead of
    # immediately advancing it on a successful response.
    #
    # @param action [Symbol] the action to check for asynchronous responses.
    #   Should be one of +:authorize+, +:purchase+, +:capture+ or +:void+.
    # @return [Boolean] whether the response is asynchronous
    def performed_async?(_action)
      false
    end

    protected

    # Represents the gateway class of this payment method
    #
    def gateway_class
      raise ::NotImplementedError, "You must implement gateway_class method for #{self.class}."
    end
  end
end

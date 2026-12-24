# frozen_string_literal: true

module SolidusAdmin
  module SolidusFormHelper
    NestedFormError = Class.new(StandardError)

    def solidus_form_for(*args, **kwargs, &block)
      form_for(*args, **kwargs, builder: SolidusAdmin::FormBuilder, &block || proc {})
    end

    def form_for(*args, **kwargs, &block)
      return super unless block

      super { |form| within_form { block.call(form) } }
    end

    def button_to(...)
      ensure_not_within_form!
      super
    end

    private

    def form_tag_html(...)
      ensure_not_within_form!
      super
    end

    def form_tag_with_body(...)
      ensure_not_within_form!
      super
    end

    def within_form
      previous = ActiveSupport::IsolatedExecutionState[:solidus_admin_within_form]
      ActiveSupport::IsolatedExecutionState[:solidus_admin_within_form] = true
      yield
    ensure
      ActiveSupport::IsolatedExecutionState[:solidus_admin_within_form] = previous
    end

    def ensure_not_within_form!
      return unless ActiveSupport::IsolatedExecutionState[:solidus_admin_within_form]

      raise NestedFormError, "Forms cannot be rendered inside of another form. " \
        "Render the form outside of it and associate fields using the `form` attribute."
    end
  end
end

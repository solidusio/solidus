# frozen_string_literal: true

class SolidusAdmin::Calculators::Form::Component < SolidusAdmin::BaseComponent
  def initialize(form:, calculators:)
    @form = form
    @calculators = calculators
  end

  def unregistered_calculator?
    calculator = @form.object.calculator
    calculator.present? && @calculators.none? { calculator.instance_of?(_1) }
  end

  def field_for(preference_name, calculator)
    field_type = calculator.preference_type(preference_name)
    field_args = {
      type: calculator.class.name,
      name: "#{@form.object_name}[calculator_attributes][preferred_#{preference_name}]",
      preference_name:,
      value: calculator.public_send("preferred_#{preference_name}")
    }

    component("ui/preference_fields/#{field_type}").new(**field_args)
  rescue SolidusAdmin::ComponentRegistry::ComponentNotFoundError => error
    component("ui/preference_fields/error").new(**field_args, error:, preference_type: field_type)
  end
end

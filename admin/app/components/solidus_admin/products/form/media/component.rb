# frozen_string_literal: true

class SolidusAdmin::Products::Form::Media::Component < SolidusAdmin::BaseComponent
  def initialize(form:)
    @form = form
  end

  def product = @form.object
end

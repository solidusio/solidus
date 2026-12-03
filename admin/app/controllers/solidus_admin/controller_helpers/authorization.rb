# frozen_string_literal: true

module SolidusAdmin::ControllerHelpers::Authorization
  extend ActiveSupport::Concern

  included do
    before_action :authorize_solidus_admin_user!

    rescue_from CanCan::AccessDenied do
      respond_to do |format|
        format.html { render "unauthorized", status: :forbidden }
        format.json { render body: nil, status: :forbidden }
      end
    end
  end

  private

  def current_ability
    @current_ability ||= Spree::Ability.new(current_solidus_admin_user)
  end

  def authorize_solidus_admin_user!
    subject = authorization_subject

    authorize! :admin, subject
    authorize! action_name.to_sym, subject
  end

  # Rules defined with a block can't be turned into a query, so the scope is
  # left as it is for them, like in the legacy backend.
  def accessible(scope)
    return scope if current_ability.has_block?(:index, scope.all.klass)

    scope.accessible_by(current_ability, :index)
  end

  def authorize_each!(records)
    records.each { authorize! action_name.to_sym, _1 }
  end

  def authorization_subject
    "Spree::#{controller_name.classify}".constantize
  rescue NameError
    raise NotImplementedError, "Couldn't infer the model class from the controller name, " \
      "please implement `#{self.class}#authorization_subject`."
  end
end

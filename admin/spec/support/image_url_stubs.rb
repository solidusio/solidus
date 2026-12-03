# frozen_string_literal: true

require "base64"

# Generating real ActiveStorage URLs in specs requires a request context and the
# ActiveStorage routes, neither of which are reliably available. Stub image URLs
# to a data URI of the fixture image so that it also renders in the browser
# without hitting the server.
module ImageUrlStubs
  FIXTURE_IMAGE_URL = "data:image/jpeg;base64,#{Base64.strict_encode64(
    Spree::Core::Engine.root.join("lib/spree/testing_support/fixtures/blank.jpg").binread
  )}"

  def stub_image_urls
    allow_any_instance_of(Spree::ActiveStorageAdapter::Attachment)
      .to receive(:url).and_return(FIXTURE_IMAGE_URL)
  end
end

RSpec.configure do |config|
  config.include ImageUrlStubs
end

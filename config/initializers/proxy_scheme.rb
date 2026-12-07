# frozen_string_literal: true

# Apache terminates TLS and proxies plain HTTP to Rails. Without this,
# url_for/redirect_to emit http:// URLs and Turbo sees mixed content.
# The vhost sets X-Forwarded-Proto; mirror it into the request scheme.
class ProxyScheme
  def initialize(app)
    @app = app
  end

  def call(env)
    if env["HTTP_X_FORWARDED_PROTO"] == "https"
      env["rack.url_scheme"] = "https"
      env["action_dispatch.request.scheme"] = "https"
    end
    @app.call(env)
  end
end

Rails.application.config.middleware.insert_before(ActionDispatch::RequestId, ProxyScheme)

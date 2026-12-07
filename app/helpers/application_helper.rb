# frozen_string_literal: true

module ApplicationHelper
  # Renders GitHub release notes (Markdown) as HTML. GitHub bodies are
  # trusted content, so the Kramdown output is inserted unescaped.
  def markdown(text)
    Kramdown::Document.new(text.to_s, input: "GFM").to_html.html_safe
  end
end

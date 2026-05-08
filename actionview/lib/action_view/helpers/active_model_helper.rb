# frozen_string_literal: true

require "active_support/core_ext/module/attribute_accessors"
require "active_support/core_ext/enumerable"
require "active_support/core_ext/string/output_safety"
require "active_support/html_safe_translation"

module ActionView
  module Helpers # :nodoc:
    module ActiveModelHelper
      # Returns the model's full error messages for +attribute+ as an array.
      # Same shape as <tt>ActiveModel::Errors#full_messages_for</tt>, but
      # opts into HTML-safe rendering: when the resolved I18n key ends in
      # +_html+, the returned entry is marked +html_safe+ and renders without
      # being escaped by ERB. This matches the same convention as Action
      # View's +translate+ helper.
      #
      # With these translations:
      #
      #   en:
      #     errors:
      #       messages:
      #         blank: "can't be blank"
      #         taken_html: "has <em>already</em> been taken"
      #
      # Plain key — entry is a regular String:
      #
      #   user.errors.add(:name, :blank)
      #   full_error_messages_for(user, :name).first
      #   # => "Name can't be blank"  (not html_safe)
      #
      # +_html+ key — entry is html_safe and renders as HTML in the view:
      #
      #   user.errors.add(:name, :taken_html)
      #   full_error_messages_for(user, :name).first
      #   # => "Name has <em>already</em> been taken"  (html_safe)
      #
      # Interpolation values and the attribute name are HTML-escaped first,
      # so user-supplied content can't break out of the message text.
      #
      # +attribute+ matches the symbol or string passed to
      # <tt>errors.add</tt> exactly. Use +:base+ to fetch base-level errors;
      # those are returned without the attribute prefix.
      def full_error_messages_for(model, attribute)
        model.errors.where(attribute).map { |error| html_safe_full_error_message(error) }
      end

      private
        # Active Model invokes the block for two distinct steps when
        # rendering a full error message: the message lookup itself, and
        # the +errors.format+ wrap that prepends the attribute name. The
        # presence of an +:message+ option on the call distinguishes them
        # — only the format wrap interpolates a +%{message}+.
        def html_safe_full_error_message(error)
          error.full_message do |key, **options|
            if options.key?(:message)
              wrap_format_with_safety(key, options)
            else
              ActiveSupport::HtmlSafeTranslation.translate(key, **options)
            end
          end
        end

        def wrap_format_with_safety(key, options)
          message = options[:message]
          if message.respond_to?(:html_safe?) && message.html_safe?
            escaped = options.merge(attribute: ERB::Util.html_escape(options[:attribute].to_s))
            I18n.translate(key, **escaped).html_safe
          else
            I18n.translate(key, **options)
          end
        end
    end

    # = Active \Model Instance Tag \Helpers
    module ActiveModelInstanceTag
      def object
        @active_model_object ||= begin
          object = super
          object.respond_to?(:to_model) ? object.to_model : object
        end
      end

      def content_tag(type, options, *)
        select_markup_helper?(type) ? super : error_wrapping(super)
      end

      def tag(type, options, *)
        tag_generate_errors?(options) ? error_wrapping(super) : super
      end

      def error_wrapping(html_tag)
        if object_has_errors?
          @template_object.instance_exec(html_tag, self, &Base.field_error_proc)
        else
          html_tag
        end
      end

      def error_message
        object.errors[@method_name]
      end

      private
        def object_has_errors?
          object.respond_to?(:errors) && object.errors.respond_to?(:[]) && error_message.present?
        end

        def select_markup_helper?(type)
          ["optgroup", "option"].include?(type)
        end

        def tag_generate_errors?(options)
          options["type"] != "hidden"
        end
    end
  end
end

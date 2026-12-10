# frozen_string_literal: true

# The page of extended settings: the settings of plugins as tiles by topic,
# each tile with a page of its own (see Additionals::SettingsTiles). A tile
# with settings saves them in AdditionalsSetting, only its own.
class AdditionalsSettingsController < ApplicationController
  layout 'admin'
  self.main_menu = false
  menu_item :extended_settings

  before_action :require_admin
  before_action :find_tile, except: :index

  helper :additionals_settings
  # The partials of the tiles are those of the plugin settings: they use the
  # helpers plugins give the settings controller of Redmine (Ruby passes
  # helpers added there later on to this controller, too)
  helper SettingsController._helpers

  def index
    @tiles = Additionals::SettingsTiles.all.group_by(&:topic)
  end

  def show
    @settings = form_values
  end

  def update
    return render_404 unless @tile.form?

    schema = Additionals::SettingsSchema.new @tile.settings, settings_params
    if schema.valid?
      AdditionalsSetting.write @tile.plugin, changed_values(schema)
      flash[:notice] = l :notice_successful_update
      redirect_to extended_setting_path(@tile.plugin, @tile.key)
    else
      @errors = schema.full_messages
      @settings = form_values.merge settings_params
      render :show, status: :unprocessable_content
    end
  end

  private

  def find_tile
    @tile = Additionals::SettingsTiles.find params[:plugin_id], params[:id]
    render_404 if @tile.nil?
  end

  def settings_params
    settings = params[:settings]
    settings.respond_to?(:to_unsafe_h) ? settings.to_unsafe_h.symbolize_keys : {}
  end

  # Only a value that differs from the one in effect is stored, and only one
  # that differs from its default: a setting left at its default follows a
  # later change of the default. Set back to its default, a setting is stored
  # as reset (nil), so no value stored before applies any longer.
  def changed_values(schema)
    current = effective_values
    defaults = Additionals::SettingsSchema.new @tile.settings
    schema.typed_settings.each_with_object({}) do |(key, value), changed|
      value = defaults[key] if value.nil?
      definition = @tile.settings[key]
      next if AdditionalsSetting.same_value? definition, value, current[key]

      changed[key] = AdditionalsSetting.same_value?(definition, value, defaults[key]) ? nil : value
    end
  end

  # The values in effect, typed: stored, else the default of the declaration
  def effective_values
    @tile.settings.keys.index_with { |key| AdditionalsSetting.value @tile.plugin, key }
  end

  def form_values
    effective_values.with_indifferent_access
  end
end

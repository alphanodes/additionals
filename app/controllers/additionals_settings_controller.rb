# frozen_string_literal: true

# The page of extended settings: the settings of plugins as tiles by topic,
# each tile with a page of its own (see SettingsTiles). A tile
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

  # Only the tiles of one topic (param topic) and of one plugin (param
  # plugin), an unknown one filters nothing. Both filters always offer all
  # their entries. Without a tile for both, the one chosen last (param
  # changed) counts and the other is dropped: no choice leads to an empty page.
  # The tiles left out are on the page as well, hidden, for the search.
  def index
    tiles = SettingsTiles.all
    @topics = tiles.to_set(&:topic)
    @plugins = tiles.filter_map(&:plugin).to_set
    @topic = @topics.find { |topic| topic.to_s == params[:topic] }
    @plugin = params[:plugin] if @plugins.include? params[:plugin]
    if filter_tiles(tiles).empty?
      params[:changed] == 'plugin' ? @topic = nil : @plugin = nil
    end
    @tiles = tiles.group_by(&:topic)
    @filtered_out = tiles - filter_tiles(tiles)
  end

  def show
    return redirect_to @tile.url if @tile.url

    @settings = form_values
  end

  def update
    return render_404 if @tile.url || !@tile.form?

    schema = Additionals::SettingsSchema.new @tile.labeled_settings, settings_params
    if schema.valid?
      save_changes changed_values(schema)
      flash[:notice] = l :notice_successful_update
      redirect_to extended_setting_path(@tile.plugin, @tile.key)
    else
      @errors = schema.full_messages
      @settings = form_values.merge settings_params
      render :show, status: :unprocessable_content
    end
  end

  private

  def filter_tiles(tiles)
    tiles.select { |tile| (!@topic || tile.topic == @topic) && (!@plugin || tile.plugin == @plugin) }
  end

  def find_tile
    @tile = SettingsTiles.find params[:plugin_id], params[:id]
    render_404 if @tile.nil?
  end

  def settings_params
    settings = params[:settings]
    settings.respond_to?(:to_unsafe_h) ? settings.to_unsafe_h.symbolize_keys : {}
  end

  # Stores the changes, the tile may react on them (after_save) with a warning
  def save_changes(changes)
    before = effective_values
    AdditionalsSetting.write @tile.plugin, changes
    return if changes.empty?

    after = effective_values
    warning = @tile.after_save(changes.keys.index_with { |key| [before[key], after[key]] })
    flash[:warning] = warning if warning.present?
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

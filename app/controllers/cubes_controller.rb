class CubesController < ApplicationController
  before_action :set_display_defaults, only: [:show]
  before_action :require_cube_owner, only: [:edit, :update, :destroy]

  def index
    @user_cubes = current_user.cubes.active
  end

  def show
    @cube = Cube.find(params[:id])
    @filter_query = ::Cubes::FilterQuery.new(filter_params[:query])
    @cube_cards = @cube.cube_cards
      .select(
        "cube_cards.*",
        "cards.name",
        "cards.type_line",
        "cards.card_text"
      )
      .active.sorted
    @cube_cards = @filter_query.apply(@cube_cards)
    @text_only = current_user.default_display == "text" 
    @image_size = current_user.default_image_size
  end

  def new
  end

  def create
    ActiveRecord::Base.transaction do
      cube = Cube.create(create_params)
      import_cards, invalid_records = DckParser.new(params[:cube][:import_file]).call
      if invalid_records.present?
        error_messages = invalid_records.map { |record| "#{record.name}: #{record.error_message}"}.join(", ").truncate_bytes(3000)
        raise "Failed to import cube: #{error_messages}"
      else
        importer = Import::DckFile.new(import_cards, cube)
        if importer.import
          redirect_to cubes_path
        else
          raise importer.errors.join(" ")
        end
      end
    end
  rescue => ex
    flash[:error] = ex.message
    redirect_to new_cube_path
  end

  def edit
  end

  def update
    import_cards, invalid_records = DckParser.new(params[:cube][:import_file]).call
    if invalid_records.present?
      error_messages = invalid_records.map { |record| "#{record.name}: #{record.error_message}"}.join(", ").truncate_bytes(3000)
      raise "Failed to update cube: #{error_messages}"
    end

    importer = Import::DckFile.new(import_cards, @cube)
    ActiveRecord::Base.transaction do
      raise importer.errors.join(" ") unless importer.sync
    end
    summary = importer.summary
    flash[:success] = "Cube updated: #{summary[:added]} added, #{summary[:restored]} restored, #{summary[:archived]} archived"
    redirect_to cube_path(@cube)
  rescue => ex
    flash[:error] = ex.message
    redirect_to edit_cube_path(@cube)
  end

  def destroy
    @cube.update!(soft_delete: true)
    flash[:success] = "Cube deleted"
    redirect_to cubes_path, status: :see_other
  end

  private

  def require_cube_owner
    @cube = Cube.find(params[:id])
    return if @cube.owner == current_user

    flash[:error] = "Only the cube owner can update it."
    redirect_to cube_path(@cube), status: :see_other
  end

  helper_method def filter_params
    return {} unless params[:filters].present?

    params.require(:filters).permit(:query, :text_only, :image_size)
  end

  def create_params
    params.require(:cube).permit(:name).merge(owner: current_user)
  end

  def set_display_defaults
    if filter_params[:text_only].present? || filter_params[:image_size].present?
      default_display = filter_params[:text_only] == "1" ? "text" : "image"
      image_size = filter_params[:image_size] || current_user.default_image_size
      current_user.update!(default_display: default_display, default_image_size: image_size, secret_key: ENV.fetch("REGISTRATION_SECRET"))
    end
  end
end

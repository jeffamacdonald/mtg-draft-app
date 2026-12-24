class DraftsController < ApplicationController
  before_action :set_display_defaults, only: [:show]
  before_action :find_draft, only: [:show, :edit, :update, :open_joining, :start, :pick_list_size, :add_participant]
  before_action :require_draft_owner, only: [ :edit, :update, :open_joining, :start, :add_participant ]
  before_action :set_context, only: [:show]
  def index
  end

  def show
    @filter_query = ::Cubes::FilterQuery.new(filter_params[:query])
    @cube_cards = @filter_query.apply(@draft.cube.cube_cards.for_display.active.sorted)

    render_cube_list if cube_list_frame_request?
  end

  def edit
    unless @draft.unstarted?
      redirect_to draft_path(@draft)
    end
  end

  def update
    @draft.update(update_params)
    redirect_to draft_path(@draft)
  end

  def open_joining
    if @draft.pending?
      @draft.update!(status: DraftStatus.joinable)
    else
      flash[:error] = "Can only open a pending draft for joining."
    end
    redirect_to draft_path(@draft), status: :see_other
  end

  def start
    if @draft.joinable?
      @draft.set_participant_positions!
      @draft.setup_picks!
      @draft.update!(status: "active")
      redirect_to draft_path(@draft)
    else
      flash[:error] = "Can only start a draft that's open for joining."
      redirect_to draft_path(@draft)
    end
  end

  def add_participant
    user = User.find_by(id: params[:user_id])
    if !@draft.unstarted?
      flash[:error] = "Can't add users once the draft has started."
    elsif user.nil? || @draft.draft_participants.exists?(user:)
      flash[:error] = "Choose a user who isn't already in the draft."
    else
      Drafts::AddParticipant.call(draft: @draft, user:)
    end
    redirect_to draft_path(@draft), status: :see_other
  end

  def new
  end

  def create
    ActiveRecord::Base.transaction do
      @draft = Draft.create(
        name: create_params[:name],
        description: create_params[:description],
        rounds: create_params[:rounds],
        timer_minutes: create_params[:timer_minutes],
        cube: Cube.active.find(create_params[:cube_id]),
        league: League.find_by(id: create_params[:league_id]),
        owner: current_user,
        status: DraftStatus.pending,
        transfers_allowed: create_params[:transfers_allowed]
      )
      @draft.draft_participants.create(user: current_user, display_name: current_user.username)
      redirect_to drafts_path
    end
  end

  def pick_list_size
    style = params[:style] if PickListComponent::STYLES.map(&:last).include?(params[:style])
    attrs = { pick_list_size: params[:text_size], pick_list_style: style }.compact
    current_user.update!(**attrs, secret_key: ENV.fetch("REGISTRATION_SECRET"))
    find_draft # reload so the participant's user carries the new size
    set_context

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "draft_#{@draft.id}_pick_list",
          render_to_string(PickListComponent.new(draft: @draft, context: @context))
        )
      end
      format.html { redirect_to draft_path(@draft) }
    end
  end

  private

  helper_method def filter_params
    return {} unless params[:filters].present?

    params.require(:filters).permit(:query, :text_only, :image_size)
  end

  def create_params
    params.require(:draft).permit(
      :name,
      :description,
      :rounds,
      :cube_id,
      :league_id,
      :timer_minutes,
      :transfers_allowed
    )
  end

  def update_params
    params.require(:draft).permit(
      :status
    )
  end

  # Searches and view switches only replace the cube list frame, so skip the rest of the page
  def cube_list_frame_request?
    cube_list_frame_header? && !@draft.unstarted?
  end

  def cube_list_frame_header?
    request.headers["Turbo-Frame"] == "cube_list"
  end

  def render_cube_list
    render partial: "drafts/cube_list", locals: {
      draft: @draft, context: @context, filter_params: filter_params,
      cube_cards: @cube_cards, ignored_terms: @filter_query.ignored
    }
  end

  def find_draft
    # The cube list doesn't need the pick grid's records, which are most of the load time
    scope = cube_list_frame_header? ? Draft.includes(:cube) : Draft.with_full_associations
    @draft = scope.find(params[:id])
  end

  def require_draft_owner
    return if @draft.owner == current_user

    flash[:error] = "Only the draft owner can manage this draft."
    redirect_to draft_path(@draft), status: :see_other
  end

  def set_display_defaults
    if filter_params[:text_only].present? || filter_params[:image_size].present?
      current_user.default_display = filter_params[:text_only] == "1" ? "text" : "image"
      current_user.default_image_size = filter_params[:image_size] || current_user.default_image_size
      current_user.save!(validate: false)
    end
  end

  def set_context
    @draft_participant = @draft.draft_participants.find { |p| p.user_id == current_user.id }

    options = {
      draft: @draft,
      draft_participant: @draft_participant,
      text_only: current_user.default_display == "text",
      image_size: current_user.default_image_size
    }
    @context = cube_list_frame_header? ? MagicCardContext.for_cube_list(**options) : MagicCardContext.for_active_draft(**options)
  end
end

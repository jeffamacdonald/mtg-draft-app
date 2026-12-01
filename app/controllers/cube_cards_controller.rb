class CubeCardsController < ApplicationController
  before_action :find_cube_card
  before_action :require_cube_owner, only: [ :edit, :update, :destroy ]

  def show
  end

  def edit
  end

  def update
    @cube_card.attributes = update_params.merge(custom_color_identity)
    if @cube_card.save
      flash[:success] = "Cube card changes saved"
      redirect_to cube_path(@cube_card.cube)
    else
      flash[:error] = "Cube card changes failed: #{@cube_card.errors.full_messages.join(" ")}"
      redirect_to edit_cube_card_path(@cube_card)
    end
  end

  def destroy
    @cube_card.update!(soft_delete: true)
    flash[:success] = "Cube card deleted"
    redirect_to cube_path(@cube_card.cube)
  end

  private

  def find_cube_card
    @cube_card = CubeCard.find params[:id]
  end

  def require_cube_owner
    return if @cube_card.cube.owner == current_user

    flash[:error] = "Only the cube owner can change its cards."
    redirect_to cube_path(@cube_card.cube), status: :see_other
  end

  def update_params
    params.require(:cube_card).permit(
      :count,
      :custom_set,
      :custom_image,
      :custom_cmc,
      custom_color_identity: []
    )
  end

  def custom_color_identity
    {
      custom_color_identity: update_params[:custom_color_identity].reject(&:blank?)
    }
  end
end

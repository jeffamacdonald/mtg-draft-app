class LeaguesController < ApplicationController
  def index
    @leagues = League.order(:name)
  end

  def new
    @league = League.new
  end

  def create
    @league = League.new(params.require(:league).permit(:name, :counted_drafts))
    if @league.save
      redirect_to league_path(@league)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @league = League.find(params[:id])
    @leaderboard = Leagues::Leaderboard.call(league: @league)
    @drafts = @league.drafts.order(created_at: :desc)
  end
end

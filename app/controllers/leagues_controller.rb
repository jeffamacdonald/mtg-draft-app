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
    set_championship
  end

  private

  # Swiss and hybrid championships show standings; hybrid and single elimination ones also show the bracket
  def set_championship
    @championship = @league.tournaments.championships.first
    return unless @championship

    @championship_rounds = championship_rounds unless @championship.swiss?
    @championship_standings = Tournaments::Standings.call(tournament: @championship) unless @championship.single_elimination?
  end

  def championship_rounds
    @championship.tournament_rounds.includes(tournament_matches: [ { player1: :draft_participant }, { player2: :draft_participant } ])
  end
end

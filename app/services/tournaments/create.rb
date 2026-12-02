# frozen_string_literal: true

module Tournaments
  # Creates a tournament for a completed draft, enrolls every participant, and pairs round 1.
  # Returns the tournament; when the options are invalid it is unsaved and has errors.
  class Create
    def self.call(draft:, kind:, swiss_rounds: nil, cut_size: nil)
      new(draft:, kind:, swiss_rounds:, cut_size:).call
    end

    def initialize(draft:, kind:, swiss_rounds:, cut_size:)
      @draft = draft
      @tournament = Tournament.new(draft:, kind:, swiss_rounds:, cut_size:)
    end

    def call
      return tournament unless valid?

      Tournament.transaction do
        tournament.save!
        draft.draft_participants.each { |draft_participant| tournament.tournament_players.create!(draft_participant:) }
        tournament.single_elimination? ? PairEliminationRound.call(tournament:) : PairSwissRound.call(tournament:)
      end
      tournament
    end

    private

    attr_reader :draft, :tournament

    def valid?
      tournament.validate
      tournament.errors.add(:draft, "must be completed") unless draft.completed?
      player_count = draft.draft_participants.count
      tournament.errors.add(:base, "needs at least 2 players") if player_count < 2
      # Up to half the players, every round can always be paired without a rematch
      if tournament.swiss_rounds.to_i > player_count / 2
        tournament.errors.add(:swiss_rounds, "can't exceed #{player_count / 2} for #{player_count} players")
      end
      tournament.errors.add(:cut_size, "can't exceed #{player_count} players") if tournament.cut_size.to_i > player_count
      tournament.errors.none?
    end
  end
end

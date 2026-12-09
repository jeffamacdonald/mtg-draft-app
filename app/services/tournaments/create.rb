# frozen_string_literal: true

module Tournaments
  # Creates a tournament for a completed draft, enrolls every participant, and pairs round 1.
  # Returns the tournament; when the options are invalid it is unsaved and has errors.
  # A championship marks its league completed and is left out of the league's leaderboard.
  class Create
    # swaps: { draft_participant_id => surrogate user id }. A blank user id drops that drafter before pairing.
    def self.call(draft:, kind:, swiss_rounds: nil, cut_size: nil, championship: false, swaps: {})
      new(draft:, kind:, swiss_rounds:, cut_size:, championship:, swaps:).call
    end

    def initialize(draft:, kind:, swiss_rounds:, cut_size:, championship:, swaps:)
      @draft = draft
      @swaps = swaps
      @tournament = Tournament.new(draft:, kind:, swiss_rounds:, cut_size:, championship:)
    end

    def call
      return tournament unless valid?

      Tournament.transaction do
        tournament.save!
        draft.league.completed! if tournament.championship?
        draft.draft_participants.each { |draft_participant| enroll(draft_participant) }
        tournament.single_elimination? ? PairEliminationRound.call(tournament:) : PairSwissRound.call(tournament:)
      end
      tournament
    end

    private

    attr_reader :draft, :tournament, :swaps

    def enroll(draft_participant)
      return tournament.tournament_players.create!(draft_participant:) unless swaps.key?(draft_participant.id)

      surrogate_id = swaps[draft_participant.id]
      tournament.tournament_players.create!(draft_participant:, surrogate_id:, dropped: surrogate_id.blank?)
    end

    def valid_swaps?
      participant_ids = draft.draft_participants.pluck(:id)
      surrogate_ids = swaps.values.compact_blank
      swaps.keys.all? { |id| participant_ids.include?(id) } &&
        surrogate_ids.uniq.size == surrogate_ids.size &&
        User.where(id: surrogate_ids).where.not(id: draft.draft_participants.select(:user_id)).count == surrogate_ids.size
    end

    def valid?
      tournament.validate
      tournament.errors.add(:draft, "must be completed") unless draft.completed?
      tournament.errors.add(:base, "has an invalid surrogate swap") unless valid_swaps?
      player_count = draft.draft_participants.count - swaps.values.count(&:blank?)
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

require "rails_helper"

RSpec.describe Tournaments::ReportMatch do
  let(:draft) { create(:draft, status: DraftStatus.completed) }
  let(:players) { 4 }
  let(:options) { { kind: "swiss", swiss_rounds: 2 } }
  let(:tournament) do
    create_list(:draft_participant, players, draft:)
    Tournaments::Create.call(draft:, **options)
  end

  def matches(round_number)
    tournament.tournament_rounds.find_by(number: round_number).tournament_matches.order(:position, :created_at)
  end

  def report(match, p1, p2, draws = 0)
    described_class.call(match:, player1_wins: p1, player2_wins: p2, draws:)
  end

  def report_round(number)
    matches(number).reject(&:reported?).each { |match| report(match, 2, 0) }
  end

  it "saves the result and marks the match reported" do
    match = matches(1).first
    report(match, 2, 1)

    expect(match.reload).to be_reported
    expect([ match.player1_wins, match.player2_wins ]).to eq([ 2, 1 ])
  end

  it "accepts draws and unfinished-game results" do
    match = matches(1).first

    expect { report(match, 1, 1, 1) }.not_to raise_error
    expect { report(match, 1, 0) }.not_to raise_error
  end

  [ [ 3, 0, 0 ], [ 2, 2, 0 ], [ 2, 1, 1 ], [ -1, 0, 0 ], [ 1, 0, -1 ] ].each do |p1, p2, draws|
    it "rejects a #{p1}-#{p2}-#{draws} score" do
      expect { report(matches(1).first, p1, p2, draws) }.to raise_error(described_class::InvalidResult)
    end
  end

  it "rejects reporting a bye" do
    create_list(:draft_participant, 3, draft:)
    bye = Tournaments::Create.call(draft:, kind: "swiss", swiss_rounds: 1).tournament_rounds.first.tournament_matches.find(&:bye?)

    expect { report(bye, 2, 0) }.to raise_error(described_class::InvalidResult)
  end

  it "does not pair the next round until every match is reported" do
    report(matches(1).first, 2, 0)

    expect(tournament.tournament_rounds.count).to eq(1)
  end

  it "pairs the next round once the last match is reported" do
    report_round(1)

    expect(tournament.tournament_rounds.count).to eq(2)
    expect(tournament.tournament_rounds.last).to be_swiss
    expect(tournament).to be_active
  end

  it "allows correcting a result while its round is the latest" do
    first, second = matches(1).to_a
    report(first, 2, 0)
    report(first, 0, 2)

    expect(first.reload.player2_wins).to eq(2)
    expect(tournament.tournament_rounds.count).to eq(1)
    expect(second).not_to be_reported
  end

  it "locks a round once the next round exists" do
    report_round(1)

    expect { report(matches(1).first, 0, 2) }.to raise_error(described_class::RoundLocked)
  end

  it "completes a Swiss tournament after its last round" do
    report_round(1)
    report_round(2)

    expect(tournament.reload).to be_completed
    expect(tournament.tournament_rounds.count).to eq(2)
  end

  it "allows correcting a result after the tournament completes" do
    report_round(1)
    report_round(2)
    match = matches(2).first

    expect { report(match, 0, 2) }.not_to raise_error
    expect(tournament.reload).to be_completed
    expect(tournament.tournament_rounds.count).to eq(2)
  end

  context "when hybrid" do
    let(:players) { 6 }
    let(:options) { { kind: "hybrid", swiss_rounds: 2, cut_size: 4 } }

    it "moves to an elimination bracket after the last Swiss round" do
      report_round(1)
      report_round(2)

      expect(tournament.tournament_rounds.count).to eq(3)
      expect(tournament.tournament_rounds.last).to be_elimination
      expect(matches(3).count).to eq(2)
    end

    it "plays the bracket through to a completed tournament" do
      report_round(1)
      report_round(2)
      report_round(3)
      expect(tournament.reload).to be_active
      report_round(4)

      expect(tournament.reload).to be_completed
      expect(matches(4).count).to eq(1)
    end
  end

  context "when single elimination" do
    let(:players) { 4 }
    let(:options) { { kind: "single_elimination" } }

    it "rejects drawn elimination results" do
      expect { report(matches(1).first, 1, 1, 1) }.to raise_error(described_class::InvalidResult)
    end

    it "completes after the final" do
      report_round(1)
      expect(tournament.reload).to be_active
      report_round(2)

      expect(tournament.reload).to be_completed
    end
  end
end

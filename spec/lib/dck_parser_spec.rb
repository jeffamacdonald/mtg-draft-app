require 'rails_helper'

RSpec.describe DckParser do
  describe '#call' do
    let(:line1) { '1 [LEB:123] Lightning Bolt' }
    let(:line2) { '1 [RAV1:321] Dark Confidant' }
    let(:file) do
      Tempfile.new(['test', '.dck']).tap do |f|
        f.puts line1
        f.puts line2
        f.close
      end
    end
    let(:expected_cards) do
      [
        Import::Card.new(count: 1, set: "LEB", collector_number: "123", name: "Lightning Bolt"),
        Import::Card.new(count: 1, set: "RAV1", collector_number: "321", name: "Dark Confidant")
      ]
    end
    let(:expected_errors) do
      []
    end

    after do
      file.unlink
    end

    # Uploads are read as binary
    subject { described_class.new(File.open(file.path, "rb")).call }

    context 'when file is valid' do
      it 'parses cards' do
        expect(subject.first).to match_array(expected_cards)
        expect(subject.last).to match_array(expected_errors)
      end
    end

    context "with accented characters in a name" do
      let(:line1) { "1 [ALL:1] Lim-Dûl's Vault" }

      it "reads them as UTF-8" do
        expect(subject.first.first.name).to eq("Lim-Dûl's Vault")
      end
    end

    context "with no file" do
      subject { described_class.new(nil).call }

      it "raises" do
        expect { subject }.to raise_error("No file attached")
      end
    end

    context "with blank lines" do
      let(:line1) { "1 [LEB:123] Lightning Bolt\n\n   " }

      it "skips them" do
        expect(subject.first).to match_array(expected_cards)
        expect(subject.last).to be_empty
      end
    end

    context "when a line has no version number" do
      let(:line1) { "1 [LEB] Lightning Bolt" }

      it "parses it without one" do
        expect(subject.first.first).to eq(Import::Card.new(count: 1, set: "LEB", name: "Lightning Bolt"))
      end
    end

    context "when a line can't be read" do
      let(:line1) { "Lightning Bolt" }

      it "reports the line" do
        expect(subject.last).to eq([ Import::InvalidRecord.new("Line 1", 'Could not be read: "Lightning Bolt"') ])
      end
    end

    context "with invalid line" do
      let(:expected_cards) do
        [ Import::Card.new(count: 1, set: "RAV1", collector_number: "321", name: "Dark Confidant") ]
      end

      context 'when one line has invalid count' do
        let(:card_name) {"Some Card"}
        let(:line1) { "0 [SET:123] #{card_name}" }
        let(:expected_errors) do
          [Import::InvalidRecord.new(name: card_name, error_message: "Count Invalid")]
        end

        it 'tracks invalid records and doesnt add record to parsed cards' do
          expect(subject.first).to match_array(expected_cards)
          expect(subject.last).to match_array(expected_errors)
        end
      end

      context 'when one line has invalid set' do
        let(:card_name) {"Some Card"}
        let(:line1) { "1 [SE:123] #{card_name}" }
        let(:expected_errors) do
          [Import::InvalidRecord.new(name: card_name, error_message: "Set Invalid")]
        end

        it 'tracks invalid records and doesnt add record to parsed cards' do
          expect(subject.first).to match_array(expected_cards)
          expect(subject.last).to match_array(expected_errors)
        end
      end

      context 'when name is empty string' do
        let(:line1) { "1 [SET:123]  " }
        let(:expected_errors) do
          [Import::InvalidRecord.new(name: "N/A", error_message: "Unknown card, name is blank")]
        end

        it 'tracks invalid records and doesnt add record to parsed cards' do
          expect(subject.first).to match_array(expected_cards)
          expect(subject.last).to match_array(expected_errors)
        end
      end
    end
  end
end

module Broadcast
  # Sends only what a pick (or skip) changed to the draft pages that are open, so each
  # viewer's search and scroll position are left alone.
  class PickUpdateJob < ApplicationJob
    queue_as :default

    def perform(participant_pick)
      draft = Draft.find(participant_pick.draft_id)
      pick = ParticipantPick.includes(:draft_participant, :grid_cube_card).find(participant_pick.id)
      participants = draft.draft_participants.includes(:user).ordered.to_a

      broadcast_pick_cell(draft, pick)
      broadcast_timer(draft)
      broadcast_pick_list_header(draft, participants)
      broadcast_picked_card(draft, participants, pick.cube_card_id) if pick.cube_card_id
    end

    private

    # The same for every viewer, so these go to the draft's shared stream

    def broadcast_pick_cell(draft, pick)
      Turbo::StreamsChannel.broadcast_replace_to(
        draft, target: "participant_pick_#{pick.id}", content: render(PickComponent.new(pick))
      )
    end

    def broadcast_timer(draft)
      Turbo::StreamsChannel.broadcast_replace_to(
        draft, target: "draft_#{draft.id}_timer",
        content: ApplicationController.render(partial: "drafts/timer", formats: [ :html ], locals: { draft: })
      )
    end

    # These vary with display settings: render once per distinct setting, then send to
    # each drafter's own stream for this draft

    def broadcast_pick_list_header(draft, participants)
      active_participant = draft.active_participant

      participants.group_by { |participant| participant.user.pick_list_size }.each do |pick_list_size, viewers|
        html = render(PickListHeaderComponent.new(
          draft:, participants:, active_participant:, font_size: PickListComponent.font_size(pick_list_size)
        ))
        broadcast_to_each(draft, viewers, "draft_#{draft.id}_pick_list_header", html)
      end
    end

    def broadcast_picked_card(draft, participants, cube_card_id)
      cube_card = draft.cube.cube_cards.for_display.sorted.find(cube_card_id)

      participants.group_by { |p| [ p.user.default_display, p.user.default_image_size ] }.each do |(display, image_size), viewers|
        context = MagicCardContext.for_picked_card(draft:, cube_card:, text_only: display == "text", image_size:)
        html = render(MagicCardComponent.new(cube_card:, context:))
        broadcast_to_each(draft, viewers, "magic_card_#{cube_card.id}", html)
      end
    end

    def broadcast_to_each(draft, participants, target, html)
      participants.each do |participant|
        Turbo::StreamsChannel.broadcast_replace_to(draft, participant.user, target:, content: html)
      end
    end

    def render(component)
      ApplicationController.render(component, layout: false)
    end
  end
end

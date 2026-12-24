class DraftStatus
  class << self
    def all
      [ pending, joinable, active, completed ]
    end

    # Before the draft starts: it's still being set up, whether or not players can join yet
    def unstarted
      [ pending, joinable ]
    end

    def pending
      "pending"
    end

    def joinable
      "joinable"
    end

    def active
      "active"
    end

    def completed
      "completed"
    end
  end
end

# Text view of a cube: one titled column per color section, side by side, one card name per line.
class CubeCardTextColumnsComponent < ViewComponent::Base
  attr_reader :cube_sections, :context

  def initialize(cube_sections:, context:)
    @cube_sections = cube_sections
    @context = context
  end
end

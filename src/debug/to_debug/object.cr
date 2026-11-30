class Object
  def to_debug(io) : Nil
    colors = Debug.settings.colors

    # ameba:disable Style/RedundantSelf
    io << self
      .pretty_inspect(indent: 2)
      .colorize(colors[:value])
  end

  def to_debug : String
    # https://github.com/crystal-lang/crystal/issues/8198
    String.build { |io| to_debug(io) }
  end
end

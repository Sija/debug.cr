module Debug
  private DEFAULT_FORMATTER = Log::Formatter.new do |entry, io|
    settings = Logger.settings
    has_prefix = false

    if settings.show_severity?
      io << entry.severity.label.rjust(6)
        .colorize(settings.severity_colors[entry.severity])
      has_prefix = true
    end
    if settings.show_datetime?
      io << ' ' if has_prefix
      io << '[' << entry.timestamp.colorize(settings.colors[:datetime]) << ']'
      has_prefix = true
    end
    if settings.show_progname?
      progname = entry.data[:progname]?.try(&.as_s?) || settings.progname
      if progname.presence
        io << ' ' if has_prefix
        io << '[' << progname.colorize(settings.colors[:progname]) << ']'
        has_prefix = true
      end
    end
    io << " -- " if has_prefix
    io << entry.message
  end

  # Builder used for the `Debug.logger`, kept separate from the global
  # `Log.builder`, so that `debug!` output is neither duplicated by bindings
  # set up by the application (like the default one, set via
  # `Log.setup_from_env`), nor lost after `Log.setup` is called.
  #
  # Use it to capture `debug!` output in specs:
  #
  # ```
  # Log.capture(builder: Debug.log_builder) do |logs|
  #   debug!(:foo)
  #   logs.check(:debug, /foo/)
  # end
  # ```
  class_getter log_builder : Log::Builder do
    Log::Builder.new.tap do |builder|
      backend = Log::IOBackend.new(STDOUT, formatter: DEFAULT_FORMATTER, dispatcher: :sync)
      builder.bind("debug.*", :trace, backend)
    end
  end

  class_property logger : Log do
    log_builder.for("debug")
  end
end

require "./logger/*"

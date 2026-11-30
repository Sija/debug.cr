module Debug
  private DEFAULT_FORMATTER = Log::Formatter.new do |entry, io|
    parts = [] of String

    Logger.settings.tap do |settings|
      if settings.show_severity? && (severity = entry.severity)
        parts << severity.label.to_s.rjust(6).colorize(settings.severity_colors[severity]).to_s
      end
      if settings.show_datetime? && (timestamp = entry.timestamp)
        parts << "[#{timestamp.to_s.colorize(settings.colors[:datetime])}]"
      end
      progname = entry.data[:progname]?.try(&.as_s?) || settings.progname
      if settings.show_progname? && progname.presence
        parts << "[#{progname.colorize(settings.colors[:progname])}]"
      end
      unless parts.empty?
        io.tap { parts.join(io, ' ') } << " -- "
      end
      io << entry.message
    end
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
